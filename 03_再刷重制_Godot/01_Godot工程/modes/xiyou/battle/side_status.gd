class_name XSideStatus
extends Control
## 右侧角色状态（Olivia_SideBattleUI Window_BattleSideStatus，正式版运行时读数）：
## - 窗口 (1280−200, 序号×121, 296, 121)，不透明度 0，内边距 0；内容是暗底：左 74px 由透明渐变到黑 0.6，其余黑 0.6。
## - 子窗口（缩放 0.6：字号 16、行高 22、文字边距 4）：名字 (0,6)；HP (8,28)、MP (16,50)、TP (24,72)，量条宽 160、高 6；
##   名字按 HP 颜色（濒危黄、死亡红）；HP/MP 为 YEP drawCurrentAndMax「当前/最大」，TP 只显示数值。
## - 护盾（ShieldSystem 钩 Window_BattleSideHP.refresh）：护盾大于 0 时，在 HP 条上按 max(生命上限, HP＋护盾) 折算，
##   从 HP 位置到 HP＋护盾位置叠一段蓝色 rgba(0,136,255,0.7)（高 6，贴行底）；HP 字样右侧 6px 写「盾＋数值」（12 号、#88ccff、描边黑 0.7，万／亿／兆…一位小数）。
##   画面对照（八戒_50，原版参照 battle_shield_side）：蓝段四种情形逐像素一致。
## - 谷雨（installNativeGuyuRuntime 489～510，参照 guyu_ui_probe）：护盾数值与蓝段按合计（其他来源＋花荫账本，XGuyu.total_shield）；
##   谷雨在队的战斗中名字行右侧写状态字（XGuyu.status_text：储备、归根／待绽／花期／生长）：名字宽收到 floor(200×0.38)＝76，
##   状态字 10 号（max(10, floor(16×0.68))）、#b7ead0，在 76～200 之间靠右。
## - 状态格（installEquipmentStatusRuntime）：(−36, 20) 36×36，有图标状态时每 1.4 秒轮换显示一个，否则深色方块里写「i」。
## - 状态格上叠一个透明按钮（同位置 32×32），悬停提示「名字：当前状态名（没有写「无图标状态」）；点击查看全部状态」，
##   点了发 cell_pressed，战斗打开状态详情（XPartyStatusPanel）。
## - 轮到输入或正在行动的角色左移 48，被选为目标时左移 24，每帧移动 4px。

const W := 296.0
const H := 121.0
const HOME_X := 1280.0 - 200.0
const MOVE_ACTIVE := 48.0
const MOVE_SELECTED := 24.0
const MOVE_SPEED := 4.0
const LH := 22.0
const FS := 16
const PAD := 4.0
const GAUGE_W := 160.0
const CYCLE_MS := 1400
const SHIELD_SEG := Color8(0, 136, 255, 179)
const SHIELD_COLOR := Color("#88ccff")
## ShieldSystem 设 outlineColor rgba(0,0,0,0.7)、outlineWidth 2；宽度被正式版封顶 0.75px（同通用细描边），颜色照设
const SHIELD_OUTLINE := Color(0, 0, 0, 0.7)
## 名字子窗口宽（Window_BattleSideStatus 宽 296 − 2×ActiveBattlerMove 48）
const NAME_W := 200.0
const GUYU_SPLIT := 76.0
const GUYU_FS := 10
const GUYU_COLOR := Color("#b7ead0")

signal cell_pressed(actor: XActor)

var actor: XActor
## 演出中的读数（XBattleScene.show_views 设、clear_views 清）；空时读实时状态
var view := {}
var active := false
var selected := false
var canvas: XMVCanvas
var cell_button: Button
var _cycle := 0
var _cycle_at := 0


func setup(a: XActor, index: int) -> void:
	actor = a
	position = Vector2(HOME_X, index * H)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas = XMVCanvas.new()
	canvas.position = Vector2(-36, 0)
	canvas.size = Vector2(W + 36, H)
	canvas.clip_contents = false
	canvas.painter = _paint
	add_child(canvas)
	cell_button = Button.new()
	cell_button.flat = true
	cell_button.focus_mode = Control.FOCUS_NONE
	cell_button.position = Vector2(-36, 20)
	cell_button.size = Vector2(32, 32)
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		cell_button.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	cell_button.pressed.connect(func(): cell_pressed.emit(actor))
	cell_button.mouse_entered.connect(func(): cell_button.tooltip_text = cell_tip())
	add_child(cell_button)


func refresh() -> void:
	canvas.queue_redraw()


## 悬停提示（installEquipmentStatusRuntime updateIconButtons 的 title）：当前轮到的那个状态名
func cell_tip() -> String:
	if actor == null:
		return ""
	var rows := XPartyStatusPanel.rows_for(actor).filter(func(r): return int(r.icon) > 0) if CELL_FILTER else []
	var name := str(rows[_cycle % rows.size()].name) if not rows.is_empty() else "无图标状态"
	return actor.display_name() + "：" + name + "；点击查看全部状态"


func _physics_process(_delta: float) -> void:
	var target := HOME_X - (MOVE_ACTIVE if active else (MOVE_SELECTED if selected else 0.0))
	if position.x < target:
		position.x = minf(position.x + MOVE_SPEED, target)
	elif position.x > target:
		position.x = maxf(position.x - MOVE_SPEED, target)
	var now := Time.get_ticks_msec()
	if now > _cycle_at:
		_cycle_at = now + CYCLE_MS
		_cycle += 1
		refresh()


func _icons() -> Array:
	return _rows().map(func(r): return int(r.icon))


func _rows() -> Array:
	if not view.is_empty():
		return view.get("cell_rows", [])
	return cell_rows(actor)


## 状态格轮换的内容（installEquipmentStatusRuntime stateRows，再滤掉没图标的）：states() 去重，只留 visibleState——
## 有名字、不是「角色血量／蓝量／…」能力项、不是纯数字、不带「战斗形象／战斗换图／视觉辅助」，且有说明（<StateNote>、描述、
## 能写出说明的特性，或 1 号无法战斗、有行动限制）；之后接强弱化（buffIconIndex，层数＝等级绝对值）。层数 stateFloor（没有按 1）。
## rules-battle-pixel2 对照改：重制原来凡带图标的状态都轮换（共 275 个带图标状态原版不进状态格，如越战越勇、出血），也不轮强弱化、不画层数。
## 回退：CELL_FILTER = false 回到原来「带图标的状态全轮、不接强弱化、不画层数」（也不排序，按 states() 顺序）。
## 顺序（rules-passive-order1）：stateRows 最后 result.sort——先按类别「异常→增益→常驻」（stateKind），同类按名字
## localeCompare(…,'zh-Hans')（拼音序，XZhCollate），V8 稳定排序、同名同类保持 states() 顺序；强弱化行一起排。
## 原版读数（battle_pixel_ref 敌群 2）995 破阵——天道诅咒（名含「诅咒」→异常）→ 1691 难度适应 → 1631 普通难度·结算伤害（都常驻）。
## rules-battle-pixel2 当时记成「按被动来源顺序」是巧合，原版并不看来源。
static var CELL_FILTER := true
## T955（方案 A）：true＝启封状态栏用「减益」页签，不可净化常驻负面归「常驻」页签（仍用负面色）；false＝回退旧「异常」页签。西游档不走这里
static var TIANQI_DEBUFF_TAB := true
const KIND_ORDER := ["异常", "增益", "常驻"]
const PARAM_NAMES := ["生命", "魔法", "物攻", "物防", "魔攻", "魔防", "敏捷", "幸运"]


static func kind_rank(k: String) -> int:
	if k == "异常" or k == "减益":
		return 0
	return 1 if k == "增益" else 2


## 数据里没写标记、但洗不掉的：归「常驻」页签，照旧用负面色（T1020 返修 1、小修）
## 前两行是自己付的代价。规则：启封实际生效的记录里，这条负面只由出手方自己人挂（自己、队友、带的装备和心法），没有一处挂给对面。
## 名单由专项 cost_rule 按记录重算对照，数据一改对不上就红。不在这里的：自己放招换来的控制（30、234、10826、10896）按来源记账（T1012）；
## 969 转化只有替身那份不洗（T905）；833 启封里没人挂，留着防旧存档。2787 击破印记卡面写明不可驱散
const UNCLEARABLE := [58, 138, 142, 460, 477, 481, 561, 768, 770, 772, 774, 786, 788, 821, 823, 827, 829, 833,
	852, 853, 962, 1043, 1265, 1400, 1423, 1623, 2720, 2776, 10819,
	2787]


static func is_perm_state(st: Dictionary) -> bool:
	if st.is_empty():
		return false
	var id := int(st.get("id", 0))
	if XResourceContext.permanent(id) or bool(st.get("tq_unclearable", false)) or (id in UNCLEARABLE and unified()):
		return true
	var nl := str(st.get("note", "")).to_lower()
	return nl.contains("<permanent>") or nl.contains("<cannot dispel>")


## O-391 侧栏格子记忆（战斗出招前停顿，Kyo 11-13）：行动里每拍一次画面快照都要给每名战斗者排一遍格子（按中文名排序），
## 一次行动几百次。结果只取决于状态表、各状态层数、强化弱化等级（和 CELL_FILTER），这几样跟上次一样就用上次的（给副本）。
## 状态表看 states_stamp（O-390 状态表记忆的版本号），所以要两个开关都开才记。回退：CELL_MEMO = false（每次现排）。
static var CELL_MEMO := true

static func cell_rows(b: XBattler) -> Array:
	if not CELL_MEMO or not XBattler.STATES_MEMO:
		return _cell_rows_now(b)
	var stamp := b.states_stamp()
	var m: Array = b._cell_memo
	if m.size() == 5 and m[0] == stamp and m[1] == b.state_floors and m[2] == b.buffs and m[3] == CELL_FILTER:
		if XActor.READ_VERIFY:
			XActor.verify_memo("cell_rows", b, m[4], _cell_rows_now(b))
		return m[4].duplicate(true)
	var out := _cell_rows_now(b)
	b._cell_memo = [stamp, b.state_floors.duplicate(), b.buffs.duplicate(), CELL_FILTER, out.duplicate(true)]
	return out

static func _cell_rows_now(b: XBattler) -> Array:
	var out := []
	var seen := {}
	for st in b.states():
		var id := int(st.get("id", 0))
		if seen.has(id):
			continue
		seen[id] = true
		var icon := int(st.get("iconIndex", 0))
		if icon <= 0 or XXufeng.lijie_hidden(b, id):  # T586 R2：施放当回合不显示力竭格子
			continue
		if not CELL_FILTER:
			out.append({"icon": icon, "stack": 1})
		elif _visible_cached(id, st):
			out.append({"icon": icon, "stack": maxi(1, b.state_floor(id)), "kind": _kind_cached(id, st, not b.state_ids.has(id)), "name": str(st.get("name", ""))})
	if not CELL_FILTER:
		return out
	for i in range(b.buffs.size()):
		var lv := int(b.buffs[i])
		if lv != 0:
			var icon := XEnemyStateIcon.buff_icon(lv, i)
			if icon > 0:
				var pname: String = PARAM_NAMES[i] if i < PARAM_NAMES.size() else ""
				var bad_k := "减益" if (XTianqi.active(XState.current) and TIANQI_DEBUFF_TAB) else "异常"
				out.append({"icon": icon, "stack": absi(lv), "kind": "增益" if lv > 0 else bad_k, "name": pname + ("强化" if lv > 0 else "弱化")})
	out = XZhCollate.stable_sort(out, func(x, y):
		return (kind_rank(x.kind) - kind_rank(y.kind)) if kind_rank(x.kind) != kind_rank(y.kind) else XZhCollate.compare(x.name, y.name))
	return out.map(func(r): return {"icon": r.icon, "stack": r.stack})


static var _re_bufftype: RegEx
static var _re_bad_type: RegEx
static var _re_good_type: RegEx
static var _re_bad_name: RegEx
static var _re_permanent: RegEx
static var _re_tq_harm: RegEx
static var _re_tq_crharm: RegEx
static var _re_tq_steal: RegEx
static var _re_tq_amp: RegEx
static var _re_tq_bad_type: RegEx

## 天启篇分类例外表。T1020 返修 1 起界面归类、净化、首领减半、减益抵抗共用这一份（见 bad_state），改一行四处一起变。
## 原则（T898 收尾 2 定稿）：
## 1. 挂给自己或队友的强化即使附带代价仍归「增益」（弹窗正文照常写清代价）；
## 2. 挂给敌人的混合状态或纯文字／脚本负面印记归「异常」；
## 3. 2776 自我极意功保留 skill_rework 显式 tianqiKind="异常"（因 tianqiKind 被符文之语/深渊武器/烙印战斗判定读取）。
const _TIANQI_KIND_OVERRIDE := {
	# --- 好坏混合但实际挂给敌人（逐条核实来源）→ 异常 ---
	789: "异常",   # 枪兵之志：W:1852 红莲魔枪 PushState 挂给敌人（双攻 -27%、双抗 +91%）
	816: "异常",   # 转魂：A:4317 转魂镜 StartAEPushState 挂给敌方全体（暴击 -50%、命中 +50%）
	818: "异常",   # 雾影：A:4320 雾影环月 PushState 挂给敌人（双攻 -27%、双抗 +91%）
	825: "异常",   # 蘸止锋鸣：A:4329 蘸止锋鸣甲 PushState 挂给敌人（全闪避 -100%、暴击 +50%）
	1643: "异常",  # 神魔之怒：Sk:2884 地狱Lv7 StartAEPushState 挂给敌方全体（敌方狂暴减双抗）
	# --- 好坏混合但主体为减益／疾病／八系易伤／削弱 → 异常 ---
	138: "异常",   # 痔疮犯了：<BuffType:疾病>，敏捷 -10%、暴击 +10%，主体为疾病减益
	618: "异常",   # 太虚：W:1680 太虚灵仗 PushState 挂给敌人（物承 -25%，其余 8 系承伤 +35%）
	625: "异常",   # 八门金锁：A:4090 PushState 挂给敌人（<BuffType:诅咒>，六维大幅降低）
	1052: "异常",  # 破阵——强者压制·削弱：造成伤害结果 ×70%，仅双攻 +5%
	# --- 纯文字／自定义脚本负面印记与减益（无标准 traits/dot 数值字段）→ 异常 ---
	25: "异常",    # 冰冷IV：<BuffType:冰冷>，敏捷 -15
	28: "异常",    # 过冷：攻击速度 -5
	106: "异常",   # 霸道真气：每层回合末受物攻×0.1 真实伤害
	108: "异常",   # 三昧真火：敌方标记，受火焰伤害时触发横扫千军
	227: "异常",   # 束缚荆棘：敏捷 -50
	241: "异常",   # 极致冰冷：<BuffType:冰冷>，敏捷 -200
	1067: "异常",  # 戮仙印记：受到「金蛟剪·断魂」「双蛟逐月」伤害 ×4
	1320: "异常",  # 万花筒增暴（天照灼烧）：<BuffType:毒>，最大生命值 ×90%
	1703: "异常",  # 免疫必中：造成伤害 -90%
	1707: "异常",  # 高频运算：造成伤害 -99%
	2627: "异常",  # 集真赤：路痴刀客施加的敌方负面印记
	2628: "异常",  # 霜痕：眼罩师祖敌方易伤印记。挂上时不判抗性，挂上后按减益：首领身上 2 回合成 1 回合，能被净化、被战意甩掉
	2629: "异常",  # 月隙：眼罩师祖敌方易伤破防印记。同霜痕
	# T1020 返修 1：同一条「挂给敌人的纯标记／脚本负面」，原来漏了的
	299: "异常",   # 暴击时：W:1658 名刀黑日挂给敌人，打出暴击时出手方得鬼神之力
	309: "异常",   # 暴击时：W:1830 尊胜法轮挂给敌人，被暴击时敏捷降低
	317: "异常",   # 暴击时：W:1764 鱼叉挂给敌人，被暴击时再被洞穿
	330: "异常",   # 破势：三连招的前置标记，下一招看它
	331: "异常",   # 鸣神：同上
	332: "异常",   # 喰天：同上
	541: "异常",   # 必爆：Sk:2766 恶鬼血统开局挂给敌人，打它必暴
	830: "异常",   # 邪光领域：A:4336 邪光猪，开局陷入愤怒的来源
	904: "异常",   # 箫歌：A:3807 晴明箫歌，原意敌方六维降低
	935: "异常",   # 破阵——恶拳：桑克莱，后续招读它增伤
	942: "异常",   # 怒拳：劲夫，被乱打引爆
	1078: "异常",  # 饮露（冻伤）：Sk:7229 挂给敌人
	1308: "异常",  # 水晶结界：爱莉，魔法射击读它
	1341: "异常",  # 气伤：挂给敌人叠层，受击时按层追加伤害
	2038: "异常",  # 火遁初级燃烧：<BuffType:灼伤>，脚本持续伤害
	2044: "异常",  # 风遁撕裂效果：<BuffType:灼伤>，脚本降双攻
	2045: "异常",  # 风遁受伤效果：<BuffType:灼伤>，受击追加伤害
	2787: "异常",  # 击破印记：每层易伤 +10%、受疗 -10%
	# --- 好坏混合但实际挂给自己／队友的强化（带代价药水、心法、双刃转换、变身）→ 增益 ---
	637: "增益",   # 不祥之力：A:4131 自身开场（终伤/爆伤 +25%，代价每回合 -10% 生命）
	651: "增益",   # 大麻烟：It:913 友方药水（双抗 +250，代价双攻 -5%、敏捷 -200）
	652: "增益",   # 精神酒：It:914 友方药水（再动 +15%，代价命中 -20%）
	653: "增益",   # 假酒：It:915 友方啤酒（经验 ×1.5，代价受疗 ×0.5、全闪避 -20%）
	667: "增益",   # 辣椒酱：It:958 友方果汁（双攻/元素强化，代价每回合 -5% 生命）
	674: "增益",   # 葡萄汁：It:965 友方果汁（双攻/元素强化，代价命中 -30%）
	697: "增益",   # 捷剑门开：己方祝福（敏捷 +36%，代价双抗下降）
	740: "增益",   # 天马典：Sk:4671 心法自身（终伤 +25%/爆伤 +50%，代价闪避/反击下降）
	748: "增益",   # 寂灭长生：Sk:4696 心法自身（生命 +50%，代价敏捷 -50%）
	790: "增益",   # 枪兵之志：W:1852 自身 PushsubState（双攻 +27%，代价双抗 -91%）
	810: "增益",   # 深V：A:4310 全队开场（终伤/爆伤 +100%/双攻 +200，代价每回合 -15% 生命）
	815: "增益",   # 转魂：A:4317 全队开场（暴击 +50%，代价命中 -50%）
	819: "增益",   # 环月：A:4320 自身 PushsubState（双攻 +27%，代价敏捷 -61%）
	843: "增益",   # 鲲鹏太和：Sk:4731 心法自身（生命 +20%，代价魔耗 ×1.5）
	847: "增益",   # 贵圈：Sk:4819 自身（敏捷 +10%，代价生命 -10%）
	1020: "增益",  # 破阵——不灭天剑：A:4512 自身（免疫死亡/双抗 +20%，代价敏捷 -20%）
	1224: "增益",  # 假酒·大：It:2897 友方啤酒（经验 ×3，代价受疗/闪避下降）
	1225: "增益",  # 假酒·超大：It:2898 友方啤酒（经验 ×5，代价受疗/闪避下降）
	1303: "增益",  # 魔法的时间到了：Sk:7306 友方转换（魔攻 +13%、物攻 -30%）
	1304: "增益",  # 物理的时间到了：Sk:7307 友方转换（物攻 +13%、魔攻 -30%）
	1526: "增益",  # 辅助：Sk:5732 自身干员形态（魔攻/魔法 +200%/敏捷 +150%，代价生命/物攻/双抗降）
	1787: "增益",  # 往世乐土：己方领域强化（命中/闪避/暴击 +33%，代价全元素承伤 +40%）
	1788: "增益",  # *往世乐土：己方领域强化（连击 +1/再动 +50%/濒死回血，代价全元素承伤 +40%）
	1790: "增益",  # 魔法的时间到了：己方攻防形态转换（魔攻 +50%/物承 -50%，代价物攻 -50%/魔承 +50%）
	1791: "增益",  # 物理的时间到了：己方攻防形态转换（物攻 +50%/魔承 -50%，代价魔攻 -50%/物承 +50%）
	1838: "增益",  # 恨魂不屈：Sk:6043 自身（伤害 +30%，代价每回合损失 20% 生命）
	2014: "增益",  # 血轮眼：Sk:5877 自身开眼（六维 +10%，代价每回合掉血/蓝）
	2019: "增益",  # 三勾玉：Sk:5879 自身开眼（六维 +10%，代价每回合掉血/蓝）
	2020: "增益",  # 万花筒：Sk:5880/5882 自身开眼（六维 +10%，代价每回合掉血/蓝）
	2441: "增益",  # 我祖我宗：Sk:7135 自身强化（伤害 +15%/连击 +1/8 系减伤，代价物魔承伤 +20%）
	846: "增益",   # 美人痔：心法 4819 挂给全队（爆伤加成，代价暴击率降低），同一心法的 847 也是增益
	2567: "增益",  # 界王拳：Sk:9943 自身变身（伤害 +15%，代价每回合损失 5% 生命）
	2770: "增益",  # 五十界王拳：Sk:10562 自身变身（伤害 +15%，代价每回合损失 5% 生命）
	1309: "增益",  # 始源之律者：己方形态切换（code 44 仅封普通招防重复，主体为己方免疫形态）
	2697: "增益",  # 附身：璇附身我方无敌换技能组（<BuffType:增益>，封旧技能类非减益）
	2765: "增益",  # 封印重劈：己方武器架势（code 44 仅封自身切换招防重复，主体为爆伤 +10%）
	2766: "增益",  # 封印多重：己方武器架势（code 44 仅封自身切换招防重复，主体为伤害 +10%）
	2767: "增益",  # 封印炮：己方武器架势（code 44 仅封自身切换招防重复，主体为火焰伤害 +10%）
	2768: "增益",  # 封印斧：己方武器架势（code 44 仅封自身切换招防重复，主体为物理伤害 +10%）
	2769: "增益",  # 封印蓄力：己方武器架势（code 44 仅封自身切换招防重复，主体为伤害 +10%）
	2786: "增益",  # 封印连斩：己方武器架势（code 44 仅封自身切换招防重复，主体为爆伤 +10%）
}

## installEquipmentStatusRuntime stateKind(s, passive)：passive＝不在 _states 里（重制：不在 state_ids，如套装状态）
## tianqiKind：天启篇改写表显式指定的页签（XTianqiSkills.rec_state 写进记录，T566），先于原版规则；西游档记录没有这一项
static func state_kind(st: Dictionary, passive: bool) -> String:
	if XTianqi.active(XState.current):
		return _tianqi_state_kind(st, passive)
	if st.has("tianqiKind"):
		return str(st.tianqiKind)
	if passive:
		return "常驻"
	if _re_bufftype == null:
		_re_bufftype = RegEx.create_from_string("(?i)<BuffType:\\s*([^>]+)>")
		_re_bad_type = RegEx.create_from_string("(?i)减益|异常|削弱|持续伤害|debuff|诅咒|暗黑|沉默|混乱|魅惑|破甲|睡眠|麻痹|中毒|封印")
		_re_good_type = RegEx.create_from_string("(?i)增益|强化|加成|buff")
		_re_bad_name = RegEx.create_from_string("诅咒|中毒|剧毒|疾病|睡眠|失明|封印|沉默|眩晕|麻痹|破甲|灼伤|流血|虚弱|异界制约|压制|威压")
		_re_permanent = RegEx.create_from_string("(?i)<Permanent>")
	var note := str(st.get("note", ""))
	var m := _re_bufftype.search(note)
	if m != null and _re_bad_type.search(m.get_string(1)) != null:
		return "异常"
	if m != null and _re_good_type.search(m.get_string(1)) != null:
		return "增益"
	if int(st.get("restriction", 0)) > 0 or int(st.get("id", 0)) == 1 or _re_bad_name.search(str(st.get("name", ""))) != null:
		return "异常"
	for t in st.get("traits", []):
		var code := int(t.get("code", 0))
		var v := float(t.get("value", 0))
		if (code == 21 and v < 1.0) or (code == 22 and v < 0.0) or code == 42:
			return "异常"
	return "常驻" if _re_permanent.search(note) != null else "增益"


## 开关（T1020 返修 1）：true＝启封里「是不是减益」只有这一份答案：界面归类、净化、首领减半、减益抵抗，以及读这些判定的几处
## （XBossStatus.kind_of、XBattleEval.harmful_state、XTianqiRunewords.is_debuff_state、XTianqiQiyinRule.debuff_state）都问 bad_state／debuff_tab。
## false＝各用各的旧判定（纯承伤提高、出伤降低、重伤、出血等漏认）。西游档一律旧判定
static var KIND_UNIFIED := true
static var _bad_cache := {}


static func unified() -> bool:
	return KIND_UNIFIED and XTianqi.active(XState.current)


## 对承受者是坏的（含常驻负面、自己放招的代价）：只管颜色。结算一律问 debuff_tab
static func bad_state(st: Dictionary) -> bool:
	var id := int(st.get("id", 0))
	if not is_same(st, XDB.rec("States", id)):
		return _tianqi_raw_kind(st, false) == "减益"
	var key := XTianqiSkills.state_key(id)
	if not _bad_cache.has(key):
		_bad_cache[key] = _tianqi_raw_kind(st, false) == "减益"
	return _bad_cache[key]


## 「减益」页签里的：坏的、又不是不可净化的常驻
static func debuff_tab(st: Dictionary) -> bool:
	return bad_state(st) and not is_perm_state(st)


## 天启篇状态分类：
## 先认显式 tianqiKind → 被动常驻 → 例外名单 → 实算数据正负效果（含 DoT/poison_tick/s2/s4/s6~9/元素承伤/G_ShuXing/伤害倍率）→ 文本标签兜底。
## T955 拍板 3：启封下不可净化的常驻负面归「常驻」页签，但 is_negative_kind 仍为 true（界面继续用负面色）。
static func _tianqi_state_kind(st: Dictionary, passive: bool) -> String:
	var raw := _tianqi_raw_kind(st, passive)
	if not TIANQI_DEBUFF_TAB:
		return "异常" if raw == "减益" else raw
	if raw == "减益" and is_perm_state(st):
		return "常驻"
	return raw


## 纯 UI 负面判定（含归入「常驻」页签的不可净化常驻负面，保证颜色仍用负面色、弹窗标「不可净化」）；西游档照 state_kind == "异常"
static func is_negative_kind(st: Dictionary, passive := false) -> bool:
	if XTianqi.active(XState.current):
		return _tianqi_raw_kind(st, passive) == "减益"
	return state_kind(st, passive) == "异常"


static func _tianqi_raw_kind(st: Dictionary, passive: bool) -> String:
	if st.has("tianqiKind"):
		var tk := str(st.tianqiKind)
		return "减益" if tk == "异常" else tk
	if passive:
		return "常驻"
	var id := int(st.get("id", 0))
	if XTianqiElementEffects.STATE_IDS.has(id):
		return "增益" if id == XTianqiElementEffects.ST_HOLY else "减益"
	if not XTianqiSkills.heal_cut_cfg(id).is_empty():
		return "减益"
	if _TIANQI_KIND_OVERRIDE.has(id):
		var ov := str(_TIANQI_KIND_OVERRIDE[id])
		return "减益" if ov == "异常" else ov
	if _re_bufftype == null:
		_re_bufftype = RegEx.create_from_string("(?i)<BuffType:\\s*([^>]+)>")
		_re_bad_type = RegEx.create_from_string("(?i)减益|异常|削弱|持续伤害|debuff|诅咒|暗黑|沉默|混乱|魅惑|破甲|睡眠|麻痹|中毒|封印")
		_re_good_type = RegEx.create_from_string("(?i)增益|强化|加成|buff")
		_re_bad_name = RegEx.create_from_string("诅咒|中毒|剧毒|疾病|睡眠|失明|封印|沉默|眩晕|麻痹|破甲|灼伤|流血|虚弱|异界制约|压制|威压")
		_re_permanent = RegEx.create_from_string("(?i)<Permanent>")
	if _re_tq_harm == null:
		_re_tq_harm = RegEx.create_from_string("(?i)<passiveHarmRi:\\s*([+-]?[\\d.]+)")
		_re_tq_crharm = RegEx.create_from_string("(?i)<passiveCrHarmRi:\\s*([+-]?[\\d.]+)")
		_re_tq_steal = RegEx.create_from_string("(?i)<DBHPLSteal:\\s*([+-]?[\\d.]+)%?>")
		_re_tq_amp = RegEx.create_from_string("(?i)<Element Amplify\\s*\\d+\\s*:\\s*([+-]?[\\d.]+)%?>")
		_re_tq_bad_type = RegEx.create_from_string("(?i)减益|异常|削弱|持续伤害|debuff|诅咒|暗黑|沉默|混乱|魅惑|破甲|睡眠|麻痹|中毒|封印|毒|损伤|疾病|眩晕|冰冷|禁咒")
	var note := str(st.get("note", ""))
	var is_perm := _re_permanent.search(note) != null
	if id == 1 or int(st.get("restriction", 0)) > 0:
		return "减益"
	var has_pos := false
	var has_neg := false
	var has_dot := false
	if st.get("dot") is Dictionary and not (st.dot as Dictionary).is_empty():  # 结算（XExtDot）读的就是这一份，不看备注里的公式
		if bool(st.dot.get("healing", false)):
			has_pos = true
		else:
			has_neg = true
			has_dot = true
	for e in st.get("effects", []):
		if not (e is Dictionary):
			continue
		var op := str(e.get("op", ""))
		if op == "poison_tick":
			has_neg = true
			has_dot = true
		elif op == "revive" or (op == "value_query" and str(e.get("query", "")) == "element_contains"):
			has_pos = true
		elif op == "mul" and str(e.get("phase", "")) == "confirm":
			var k := float(e.get("k", 1.0))
			if k < 1.0 - 1e-6:
				has_neg = true
			elif k > 1.0 + 1e-6:
				has_pos = true
		elif op == "mul" and str(e.get("phase", "")) == "react":
			var k2 := float(e.get("k", 1.0))
			if k2 > 1.0 + 1e-6:
				has_neg = true
			elif k2 < 1.0 - 1e-6:
				has_pos = true
	for t in st.get("traits", []):
		var code := int(t.get("code", 0))
		var d := int(t.get("dataId", 0))
		var v := float(t.get("value", 0.0))
		match code:
			21:
				if v < 1.0 - 1e-6: has_neg = true
				elif v > 1.0 + 1e-6: has_pos = true
			22:
				if v < -1e-6: has_neg = true
				elif v > 1e-6: has_pos = true
			23:
				if d in [1, 2, 3, 5, 9]:
					if v < 1.0 - 1e-6: has_neg = true
					elif v > 1.0 + 1e-6: has_pos = true
				elif d in [4, 6, 7, 8]:
					if v > 1.0 + 1e-6: has_neg = true
					elif v < 1.0 - 1e-6: has_pos = true
			11:
				if d == 10:
					if v < 1.0 - 1e-6: has_neg = true
					elif v > 1.0 + 1e-6: has_pos = true
				else:
					if v > 1.0 + 1e-6: has_neg = true
					elif v < 1.0 - 1e-6: has_pos = true
			12, 13:
				if v > 1.0 + 1e-6: has_neg = true
				elif v < 1.0 - 1e-6: has_pos = true
			14, 34, 43, 61:
				has_pos = true
			42, 44:
				has_neg = true
			62:
				if d in [1, 2]: has_pos = true
	for gv in XPower.state_params(st):
		if float(gv) < -1e-6: has_neg = true
		elif float(gv) > 1e-6: has_pos = true
	for mh in _re_tq_harm.search_all(note):
		var hv := float(mh.get_string(1))
		if hv < -1e-6: has_neg = true
		elif hv > 1e-6: has_pos = true
	for mc in _re_tq_crharm.search_all(note):
		var cv := float(mc.get_string(1))
		if cv < -1e-6: has_neg = true
		elif cv > 1e-6: has_pos = true
	for ms in _re_tq_steal.search_all(note):
		var sv := float(ms.get_string(1))
		if sv < 100.0 - 1e-6: has_neg = true
		elif sv > 100.0 + 1e-6: has_pos = true
	for ma in _re_tq_amp.search_all(note):
		var av := float(ma.get_string(1))
		if av < -1e-6: has_neg = true
		elif av > 1e-6: has_pos = true
	if has_neg and not has_pos:
		return "减益"
	if has_pos and not has_neg:
		return "常驻" if is_perm else "增益"
	if has_dot:
		return "减益"
	var m := _re_bufftype.search(note)
	if m != null and _re_tq_bad_type.search(m.get_string(1)) != null:
		return "减益"
	if m != null and _re_good_type.search(m.get_string(1)) != null:
		return "常驻" if is_perm else "增益"
	if has_neg:
		return "减益"
	if _re_bad_name.search(str(st.get("name", ""))) != null:
		return "减益"
	return "常驻" if is_perm else "增益"


const _HIDDEN_NAME := "^角色(?:血量|蓝量|生命|魔法|物攻|魔攻|物防|魔防|敏捷|幸运)$"
static var _re_hidden: RegEx
static var _re_note: RegEx
static var _re_strip: RegEx


static var _visible_cache := {}
static var _kind_cache := {}


## state_kind 按（状态号、是否被动）缓存：被动恒为「常驻」，不进缓存；只缓存数据库原条（XDB.rec 同一个字典），
## states() 换过的视图（XZhenqi.pojia_state 改特性 21 的倍率，可能改变「异常」判定）每次现算（审查第 76 期）
static func _kind_cached(id: int, st: Dictionary, passive: bool) -> String:
	if passive and not st.has("tianqiKind"):
		return "常驻"
	if not is_same(st, XDB.rec("States", id)):
		return state_kind(st, false)
	var key := (("tq1:" if TIANQI_DEBUFF_TAB else "tq0:") if XTianqi.active(XState.current) else "xy:") + str(XTianqiSkills.state_key(id))
	if not _kind_cache.has(key):
		_kind_cache[key] = state_kind(st, false)
	return _kind_cache[key]


## 状态数据不变（同号同一条），按号缓存；画面快照每条日志都要算。天启篇改写过的状态另存（state_key，T566）：
## 两种存档的说明不同，同一次开游戏里换档不能串
static func _visible_cached(id: int, st: Dictionary) -> bool:
	var key = [XTianqiSkills.state_key(id), XTianqiGearCard.STATE_FX_ONE]
	if not _visible_cache.has(key):
		_visible_cache[key] = visible_state(st)
	return _visible_cache[key]


## installEquipmentStatusRuntime visibleState
static func visible_state(st: Dictionary) -> bool:
	if _re_hidden == null:
		_re_hidden = RegEx.create_from_string(_HIDDEN_NAME)
		_re_note = RegEx.create_from_string("(?i)<(?:StateNote|STATE_HELP|ステートヘルプ)\\s*>([\\s\\S]*?)</(?:StateNote|STATE_HELP|ステートヘルプ)\\s*>")
		_re_strip = RegEx.create_from_string("(?i)\\\\[a-z]+\\[[^\\]]*\\]|<[^>]*>|\\\\[{}.!|><^]")
	var name := str(st.get("name", ""))
	if name == "" or _re_hidden.search(name) != null or name.is_valid_int() or name.contains("战斗形象") or name.contains("战斗换图") or name.contains("视觉辅助"):
		return false
	return has_description(st)


## stateDescription 不为空：<StateNote> 或描述（去掉转义码与标签后），否则能写出说明的特性，否则 1 号或有行动限制
## 启封问同一个函数写不写得出东西（T946 返修）：只有 <G_ShuXing> 的状态以前整条不显示
static func has_description(st: Dictionary) -> bool:
	if XTianqiGearCard.state_fx_on():
		if XTianqiGearCard.state_text(st) == "":
			return false
		if int(st.get("iconIndex", 0)) > 0 or XPower.state_params(st).any(func(x): return float(x) != 0.0):
			return true
		# 没图标、原来也不列的内部号（命运-火1、终30……）不新露出来
	var m := _re_note.search(str(st.get("note", "")))
	var raw := m.get_string(1) if m != null else str(st.get("description", ""))
	if _re_strip.sub(raw, "", true).strip_edges() != "":
		return true
	for t in st.get("traits", []):
		var code := int(t.get("code", 0))
		var v := float(t.get("value", 0))
		if (code == 21 and v != 1.0) or (code == 22 and v != 0.0) or code in [23, 61, 33, 34, 11, 13, 14, 42, 43] \
				or (code == 62 and int(t.get("dataId", -1)) in [0, 1, 2, 3]):
			return true
	return int(st.get("id", 0)) == 1 or int(st.get("restriction", 0)) > 0


func _paint(c: XMVCanvas) -> void:
	if actor == null:
		return
	XActor.read_begin()  # 只读窗口缓存（O-348）：画一格侧栏只读这名角色的能力值
	_paint_now(c)
	XActor.read_end()

func _paint_now(c: XMVCanvas) -> void:
	var ox := 36.0   # 画布向左多出状态格的 36px
	var dark := Color(0, 0, 0, 0.6)
	var w1 := ceilf(W / 4.0)
	c.gradient(Rect2(ox, 0, w1, H), Color(0, 0, 0, 0), dark)
	c.draw_rect(Rect2(ox + w1, 0, W - w1, H), dark)
	# 状态格
	var rows := _rows()
	if rows.is_empty():
		c.draw_rect(Rect2(ox - 36 + 1, 21, 30, 30), Color8(20, 35, 55, 230))
		c.text("i", ox - 36, 20, 32, "center", XUI.TEXT, 22, 36)
	else:
		var row: Dictionary = rows[_cycle % rows.size()]
		c.icon(int(row.icon), ox - 36, 20)
		if int(row.stack) > 1:  # drawText(层数, 0, 12, 30, 'right')，12 号
			c.text(str(row.stack), ox - 36, 20 + 12, 30, "right", XUI.TEXT, 12, 36)
	# 名字（谷雨状态字在右）
	var v := _v()
	var info := str(v.get("guyu_text", ""))
	c.text(actor.display_name(), ox + PAD, 6, GUYU_SPLIT if info != "" else NAME_W, "left", _hp_color(), FS, LH)
	if info != "":
		c.text(info, ox + GUYU_SPLIT, 6, NAME_W - GUYU_SPLIT, "right", GUYU_COLOR, GUYU_FS, LH)
	# HP / MP / TP
	var shield := float(v.get("shield", 0.0)) + float(v.get("guyu_shield", 0.0))
	var shield_label := "盾" + shield_text(shield) if shield > 0.0 else ""
	var shield_width := c.text_width(shield_label, 12) + 10.0 if shield_label != "" else 0.0
	_param(c, ox + 8 + PAD, 28, "HP", v.hp, v.mhp, XUI.GAUGES.hp, _hp_color(), true, shield_width)
	if shield_label != "":
		_shield(c, ox + 8 + PAD, 28, v, shield, shield_label)
	_param(c, ox + 16 + PAD, 50, "MP", v.mp, v.mmp, XUI.GAUGES.mp, XUI.TEXT, true)
	_param(c, ox + 24 + PAD, 72, "TP", v.tp, v.mtp, XUI.GAUGES.tp, XUI.TEXT, false)


## T572 西游档卡顿（O-680）：没有画面快照时（行动之间、输入指令中状态格轮换重画）实时读的上限值包进只读窗口（O-348），
## 一行里最大 HP／MP／TP、护盾各读一次能力值，原来每读一次都重建整张技能表（玩家存档清快照那一帧约 0.4 秒）。只读，不写。
## 回退：LIVE_WINDOW = false（不包窗口，同原来）
static var LIVE_WINDOW := true


func _v() -> Dictionary:
	if not view.is_empty():
		return view
	if not LIVE_WINDOW:
		return _v_now()
	XActor.read_begin()
	var v := _v_now()
	XActor.read_end()
	return v


func _v_now() -> Dictionary:
	return {"hp": actor.hp, "mhp": actor.mhp, "mp": actor.mp, "mmp": actor.mmp, "tp": actor.tp, "mtp": actor.max_tp(), "dead": actor.is_dead(),
		"shield": actor.shield, "guyu_shield": XGuyu.shield_of(actor), "guyu_text": XGuyu.status_text(actor)}


func _shield(c: XMVCanvas, x: float, y: float, v: Dictionary, s: float, label: String) -> void:
	var seg := shield_segment(v.hp, v.mhp, s, x)
	if seg.y > seg.x:
		c.draw_rect(Rect2(seg.x, y + LH - 6.0, seg.y - seg.x, 6.0), SHIELD_SEG)
	c.text(label, x + c.text_width("HP", FS) + 6.0, y, c.text_width(label, 12) + 4.0, "left", SHIELD_COLOR, 12, LH, 1.0, 1.0, Vector2.ZERO, SHIELD_OUTLINE)


## 蓝段的起止 x（HP 位置到 HP＋护盾位置，按 max(生命上限, HP＋护盾, 1) 折算，取整同原版 Math.floor）
static func shield_segment(hp: float, mhp: float, s: float, x: float) -> Vector2i:
	var mx := maxf(maxf(mhp, hp + s), 1.0)
	return Vector2i(int(floorf(x + GAUGE_W * minf(hp / mx, 1.0))), int(floorf(x + GAUGE_W * minf((hp + s) / mx, 1.0))))


## formatShieldText：一万起按 万／亿／兆／京／垓／秭／穰／沟／涧／正／载 取一位小数，以下取整
static func shield_text(value: float) -> String:
	var large := XXiyouNumber.scientific_override(value)
	if large != "":
		return large
	const UNITS := [[1e44, "载"], [1e40, "正"], [1e36, "涧"], [1e32, "沟"], [1e28, "穰"], [1e24, "秭"], [1e20, "垓"],
		[1e16, "京"], [1e12, "兆"], [1e8, "亿"], [1e4, "万"]]
	for u in UNITS:
		if value >= u[0]:
			return "%.1f%s" % [value / u[0], u[1]]
	return XMenu.int_text(floorf(value))


func _param(c: XMVCanvas, x: float, y: float, label: String, cur: float, mx: float, colors: Array, color: Color, with_max: bool, shield_width := 0.0) -> void:
	c.gauge(x, y, GAUGE_W, cur / mx if mx > 0 else 0.0, colors[0], colors[1], LH)
	c.text(label, x, y, 44, "left", XUI.SYSTEM, FS, LH)
	if not with_max:
		c.text(XMenu._group(cur), x + GAUGE_W - 64, y, 64, "right", color, FS, LH)
		return
	# YEP drawCurrentAndMax
	var current := XXiyouNumber.grouped(cur)
	var maximum := XXiyouNumber.grouped(mx)
	var vw := c.text_width(maximum, FS)
	var label_end := x + c.text_width("HP", FS)
	if XXiyouNumber.large(cur) != "" or XXiyouNumber.large(mx) != "":
		label_end += shield_width + 4.0
		vw = minf(maxf(vw, c.text_width(current, FS)), maxf(x + GAUGE_W - label_end, 1.0))
	var sw := c.text_width("/", FS)
	var x1 := x + GAUGE_W - vw
	var x2 := x1 - sw
	var x3 := x2 - vw
	if x3 >= label_end:
		c.text(current, x3, y, vw, "right", color, FS, LH)
		c.text("/", x2, y, sw, "right", XUI.TEXT, FS, LH)
		c.text(maximum, x1, y, vw, "right", XUI.TEXT, FS, LH)
	else:
		c.text(current, x1, y, vw, "right", color, FS, LH)


func _hp_color() -> Color:
	var v := _v()
	if v.dead:
		return XUI.DEATH
	if v.hp < v.mhp / 4.0:
		return XUI.CRISIS
	return XUI.TEXT
