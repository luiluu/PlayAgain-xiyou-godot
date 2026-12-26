# 交付：luiluu/t959

- 车道／工作者：B 界面／小A（gemini-4-neon＋high，T959）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·T959·未经审查】启封传送页掉落物详情面板重做与列表防压掉率（dev.待定）

- 玩家可见：启封存档下传送页掉落物详情改为不透明暗幕弹窗，顶栏固定展示图标、品质色名称、中文类型与需求等级及右上角独立两位小数掉率，正文直接复用背包装备卡／物品卡／材料卡／技能书卡渲染并支持键盘、手柄、滚轮、触屏拖动滚动及点击带下划线状态名查看说明小弹窗，底栏固定提示与关闭按钮；同页掉落列表按掉率精确留宽并对长名微缩／省略，消除名字压掉率与切数字问题。
- 守卫与回退：掉落物详情新面板与掉落列表防压字均仅在 `XMapTransferScene.DETAIL_V2` 与 `XTianqi.active(XState.current)` 同时为真时启用；`DETAIL_V2 = false` 回退原 `_paint_detail` 与旧列表画法；西游档画面逐像素零变动。
- 实现：`modes/xiyou/ui/skin/skin_drop_detail.gd`（新增 `XSkinDropDetail`）、`modes/xiyou/ui/skin/skin_card.gd`（新增默认关闭的 `embed` 嵌入滚动模式）、`modes/xiyou/ui/map_transfer.gd`（接入新面板、多端交互与 `fit_drop_cell` 列表防压字）、`modes/xiyou/core/tianqi_state_tip.gd`（`extract_hints` 补齐 `PushsubState`／`StartRomActPushState`／`StartRomEmePushState`／`HitTraitState`，使自身附加状态「陨星」「无轩」同步标细虚线并可点开说明弹窗）。
- 验证：`xiyou_t959_drop_detail` 35/35（全库 1515 件启封可掉落物逐件扫描、1271 件装备与背包装备卡逐项数字一致、双端 1515 件列表零压字、键鼠手柄触屏全链路交互、极光剑一陨星／无轩状态弹窗实测与西游档逐像素 diff=0）、`xiyou_transfer` 53/53、`xiyou_transfer_touch` 12/12、`xiyou_ui_skin_4b` 123/123、`xiyou_tianqi_gear_card` 138/138、`xiyou_tianqi_state_text` 99/99；`语法检查.py` 0 问题；`发行空壳.py check` 通过（161 个脚本，1763 个函数都有）。
- 云端：没跑云端（派单明确要求「只跑专项和直接相关几场，不推云端」，留给合批）。

## 交接板

- 下一步：送核查后合并进启封合批分支。
- 用户试玩说明：启封档打开地图传送 → 选地图 → 掉落列表（长名不再压掉率）→ 点击或确定查看掉落物详情，可滚动查看完整词条并点击带下划线状态名看状态说明。
- 需要用户决定：无

## 进度账

- 传送页掉落物详情重做（T959）：0% → 100%，全库可掉落物扫描、固定特性逐条核查、数字一致性、双端列表零压字、状态弹窗、多端交互、26 张入仓截图及西游档零变动均已通过验证。

## 协调四条补查与全库固定特性对照表

### 1. 游侠将军护手「游侠箭术」与全库旧面板有、新面板未显示的固定特性对照（全库 1,271 件启封可掉落装备，共 2,920 条旧特性，trace 丢弃 242 条；结论：仍生效 0 条、漏写 0 条、已取消／原版空文案 242 条）

| 分类 | 涉及装备与代表条目 | 状态 | 启封实战依据（代码／数据） |
| --- | --- | --- | --- |
| 游侠将军护手（`armor:480`） | `特效:游侠箭术(你的钉刺射击及后跳射击会额外造成一次伤害)` | 已取消 | 玩家可学的技能书 `117 钉刺射击` 与 `453 后跳射击` 在 `modes/xiyou/tianqi_data/general_books.json` 均执行 `drop_if`＋`keep_effects: 1`，原版 `if user.hasArmor($dataArmors[480])` 额外一段分支已剥离；未改写的 `455 后跳射击` 全库无职业与技能书学习出口（`xiyou_tianqi_gear_card.gd:74`）。背包装备卡（`XTianqiGearCard`）亦不显示。 |
| 其余通用技能书条件连段装备（15 件） | `armor:241` 罗伊·马斯坦的火焰手套（炎柱术）、`armor:483` 波动长袍（奥术波动）、`weapon:472` 传承:乱披风（狂风斧法）、`armor:491` 影子兜帽（影杀）、`weapon:673` 冲阵长枪（冲锋）、`armor:484` 波纹之靴（奥术波动）、`armor:574` 斗魂护胸（碎骨腿）、`weapon:1024` 大骑士长枪（冲锋）、`armor:1008` 疾风束带（肆虐之风）、`armor:1033` 炽烈之魂长袍（炽烈火柱）、`armor:1086` 重力之拳（重力投杀）、`weapon:1100` 灾厄（坍缩黑洞）、`armor:1566` 霜魂头冠（星辰碎冰）、`armor:1574` 破军长靴（破军枪法）、`armor:3664` 小龙人（奥术波动额外攻击 2 次） | 已取消 | `general_books.json` 对玩家可学的 `275 炎柱术`、`282 奥术波动`（`drop_if 484`＋`effects_remove [44,74]`＋改挂 `armor:3746 奥术璀璨外套`）、`449 冲锋`、`452 碎骨腿`、`784 炽烈火柱`、`787 肆虐之风`、`794 无畏冲锋`、`949 星辰碎冰`（改挂 `armor:1600 凛霜`）、`956 汲血斩` 等均已剥离或转移条件连段分支（转移后的 `3746 奥术璀璨外套`、`1600 凛霜` 新面板均已正确写出追加段数）；带旧分支的 `207/289/454/455/995/1271/1272/2260/2409/3647/10472` 均无学习出口。 |
| 九线停用：再动／攻击次数／技能再释放（89 条，83 件装备） | 如 `weapon:2011` 天道制裁·混沌至高（再动+5）、`armor:4536` 神魔战纹（再动+25% 再释放+25%）、`weapon:1840` 飞龙裂日（攻击次数+1）、`weapon:1506` 光头强的电锯、`weapon:462` 渡鸦、`armor:3603` 魔瞳宝冠等 | 已取消 | `XTianqiLedger.nine_kept_traits_of` 在启封停用装备 `trait 34`（连击）、`trait 61`（再动）与 `AgainUse*`（再释放）；深渊武器单独生效的攻次已从 `XTianqiAbyssWeapons` 直出显示。 |
| 坐骑改表（25 条，4 件坐骑） | `armor:7998/4473` 嘶风逐日驹、`armor:7997` 光明独角兽、`armor:4472` 白马（原版回复/成长/再动/全伤/技能） | 已取消 | `XTianqiGear.plain_mount` 在启封改由坐骑表直读敏捷与先制率（如 `+5% 敏捷`、`+3% 先制`），原版备注特性不生效。 |
| 启封不读的旧备注标签、空状态与无钩子（10 条，8 件装备） | `weapon:1354` 毒蛇之翼、`armor:2544` 腐烂指环（`<BuffTimeAdd>`）；`armor:2939` 圣祷、`armor:2940` 杉达斯特,沙尘护手（`<ImmunityBuff>`）；`weapon:1355` 蛇牙爪、`weapon:1356` 猩红毒针（`State 178 虚弱剧毒` 无 `traits` 与 `<G_ShuXing>`）；`weapon:954` 城墙摧毁者、`weapon:1552` 烧火棍（`Replace Attack` 技能未挂自损/减敏状态）；`weapon:426` 碎骨巨棒（无钩子代码） | 已取消 | 对应标签／状态／钩子在启封实战均未读取或无实际属性效果。 |
| 装备侧直接写的掉宝标签（1 条） | `armor:2579` 哥布林大盗（`物品掉落率 +25%`） | 已取消 | `XTianqiDrop.sources_of` 只从被动技能读取 `passiveIRUP`，直接写在装备 `<meta>` 上的掉宝率实战不生效。 |
| 原版数据库未配对应特性／标签的空文案或已由实读行取代（91 条） | 纯数值空文案 77 条（如 `armor:1654` 弹跳之靴仅配闪避未配暴闪、`weapon:715` 陨石杖未配暴击 trait）；非纯数值空文案 14 条（`weapon:1733/1734` 无 `SkillPass`、`armor:2604` 无 `SkillTypesDvup`、`weapon:1125` 无 `EnemyRaceBo`、`armor:3765` 无 `passiveHarmRe`、`armor:4085` 无魔法技增伤、`weapon:1681` 无 `elementAmplifyN`、`weapon:1685/1686` 与 `armor:4311` 无 `SkillTypesDvup`、`armor:4107` 无 `ConsumeReduce`、`armor:4536` 无独立伤害倍率等）；另 `armor:3588` 仁德、`armor:4079` 刑天盾、`armor:4288` 赤珠指环、`armor:4538` 游戏王的嘴炮实际生效的状态已由 `push_rows` 在新面板完整写出，不重复抄旧文案。 | 已取消／不重复 | 数据库 `traits`／`meta` 中无对应生效数据（实读原则不编造），已生效项均在 `gear_own`／`gear_kv` 中完整展示。 |

### 2. 掉落列表防压掉率
- `map_transfer.gd` 新增 `fit_drop_cell`（仅启封 `_detail_v2_on()` 启用，西游档不变）：按当前掉率文本宽精确留位（18 号等宽数字，右距 6px、列间净空 8px），物品名在剩余净宽内用 `XSkinList.fit_text(..., 19, 15)` 先微缩再末尾省略。
- 全库 1,515 件可掉落物在电脑 1280×720 与手机横屏 2340×1080（1560×720）逐件扫描均 0 压字、0 切数字；点名条目（设计图:狼神爪、游侠将军护手、宠物口粮:棒棒糖、可口的蘑菇、地心之魂法帽、初级副本挑战符文）已实拍验证。

### 3. 状态名下划线与弹窗说明（「陨星」「无轩」原因）
- 原因：极光剑一的「陨星」（`State 770`）和「无轩」（`State 774`）均带 `<DNShow>`（全局状态索引按规则跳过 `<DNShow>`，需靠 `state_hints` 命中），且装备备注使用的是 `<PushsubState770: 100%>`／`<PushsubState774: 100%>`；`XTianqiStateTip.extract_hints` 原正则漏掉了 `PushsubState`（及 `StartRomActPushState`／`StartRomEmePushState`／`HitTraitState`），导致这两条没进 `state_hints` 而未画下划线。
- 修复：补齐 `XTianqiStateTip.extract_hints` 正则后，770「陨星」与 774「无轩」均正常带下划线；实测在掉落详情面板点击「陨星」可正常弹出状态说明小弹窗（不盖点击行、不出视口安全区，按取消先关小弹窗不穿透关掉详情面板），已补电脑与手机双端实拍图。

### 4. 极光剑一需求等级核实
- 实查 `Weapons.json[4002]`（极光剑一）：`meta.req_level == "1"`、`<pos=APs text=等级需求:1 ...>`，确实为 1 级（无等级门槛）。与背包装备卡 `XTianqiGearCard.build`（`lv > 1` 才展示等级需求）保持同一口径，非漏显。

## 入仓实机截图（`00_项目管理/交付截图/luiluu_t959/`）

- 改前改后并排：[对比_改前改后_游侠将军护手.jpg](../交付截图/luiluu_t959/对比_改前改后_游侠将军护手.jpg)、[对比_改前改后_极光剑一.jpg](../交付截图/luiluu_t959/对比_改前改后_极光剑一.jpg)
- 掉落列表防压掉率：[pc_00_列表_五层防重叠.jpg](../交付截图/luiluu_t959/pc_00_列表_五层防重叠.jpg)、[pc_00b_列表_四层防重叠.jpg](../交付截图/luiluu_t959/pc_00b_列表_四层防重叠.jpg)、[mobile_00_列表_五层防重叠.jpg](../交付截图/luiluu_t959/mobile_00_列表_五层防重叠.jpg)
- 状态名点击弹窗：[pc_02b_状态弹窗_陨星.jpg](../交付截图/luiluu_t959/pc_02b_状态弹窗_陨星.jpg)、[mobile_02b_状态弹窗_陨星.jpg](../交付截图/luiluu_t959/mobile_02b_状态弹窗_陨星.jpg)
- 电脑 1280×720 全套：[pc_01_短内容_掩面帽.jpg](../交付截图/luiluu_t959/pc_01_短内容_掩面帽.jpg)、[pc_02_最长内容_极光剑一.jpg](../交付截图/luiluu_t959/pc_02_最长内容_极光剑一.jpg)、[pc_02_最长内容_极光剑一_滚到底.jpg](../交付截图/luiluu_t959/pc_02_最长内容_极光剑一_滚到底.jpg)、[pc_03_武器_风后奇门.jpg](../交付截图/luiluu_t959/pc_03_武器_风后奇门.jpg)、[pc_04_防具_游侠将军护手.jpg](../交付截图/luiluu_t959/pc_04_防具_游侠将军护手.jpg)、[pc_04b_防具特效_游戏王的嘴炮.jpg](../交付截图/luiluu_t959/pc_04b_防具特效_游戏王的嘴炮.jpg)、[pc_05_材料_狼神毛皮.jpg](../交付截图/luiluu_t959/pc_05_材料_狼神毛皮.jpg)、[pc_06_物品_止血草.jpg](../交付截图/luiluu_t959/pc_06_物品_止血草.jpg)、[pc_07_技能书_暴风雪.jpg](../交付截图/luiluu_t959/pc_07_技能书_暴风雪.jpg)
- 手机横屏 2340×1080 全套：[mobile_01_短内容_掩面帽.jpg](../交付截图/luiluu_t959/mobile_01_短内容_掩面帽.jpg)、[mobile_02_最长内容_极光剑一.jpg](../交付截图/luiluu_t959/mobile_02_最长内容_极光剑一.jpg)、[mobile_02_最长内容_极光剑一_滚到底.jpg](../交付截图/luiluu_t959/mobile_02_最长内容_极光剑一_滚到底.jpg)、[mobile_03_武器_风后奇门.jpg](../交付截图/luiluu_t959/mobile_03_武器_风后奇门.jpg)、[mobile_04_防具_游侠将军护手.jpg](../交付截图/luiluu_t959/mobile_04_防具_游侠将军护手.jpg)、[mobile_04b_防具特效_游戏王的嘴炮.jpg](../交付截图/luiluu_t959/mobile_04b_防具特效_游戏王的嘴炮.jpg)、[mobile_05_材料_狼神毛皮.jpg](../交付截图/luiluu_t959/mobile_05_材料_狼神毛皮.jpg)、[mobile_06_物品_止血草.jpg](../交付截图/luiluu_t959/mobile_06_物品_止血草.jpg)、[mobile_07_技能书_暴风雪.jpg](../交付截图/luiluu_t959/mobile_07_技能书_暴风雪.jpg)
- 西游档像素零变动确认：[xiyou_unchanged_1280x720.jpg](../交付截图/luiluu_t959/xiyou_unchanged_1280x720.jpg)

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XSkinCard.setup` | 2048 处（`git grep -nE '[^[:alnum:]_]setup[[:space:]]*\(' -- '*.gd'`） | 调用方 2048 处逐处结论：仅在新增可选字段 `embed` 为真且 `_embed_body != null` 时重绘嵌入画布，其余现有调用方 `embed == false` 且 `_embed_body == null`，行为零变动 |
| `XSkinCard.scroll_by` | 17 处（`git grep -nE '[^[:alnum:]_]scroll_by[[:space:]]*\(' -- '*.gd'`） | 调用方 17 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时追加重绘 `_embed_body`，既有展开浮层 `_sheet` 逻辑不变 |
| `XSkinCard.toggle_category_tip` | 6 处（`git grep -nE '[^[:alnum:]_]toggle_category_tip[[:space:]]*\(' -- '*.gd'`） | 调用方 6 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时同步 `refresh_embed()`，现有调用方零影响 |
| `XSkinCard.open_state_popup` | 19 处（`git grep -nE '[^[:alnum:]_]open_state_popup[[:space:]]*\(' -- '*.gd'`） | 调用方 19 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时追加重绘 `_embed_body`，不影响现有状态弹窗 |
| `XSkinCard.close_state_popup` | 28 处（`git grep -nE '[^[:alnum:]_]close_state_popup[[:space:]]*\(' -- '*.gd'`） | 调用方 28 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时追加重绘 `_embed_body`，不影响现有状态弹窗 |
| `XSkinCard.focus_state` | 4 处（`git grep -nE '[^[:alnum:]_]focus_state[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时追加重绘 `_embed_body`，不影响现有焦点 |
| `XSkinCard.step_state_focus` | 3 处（`git grep -nE '[^[:alnum:]_]step_state_focus[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时追加重绘 `_embed_body`，不影响现有焦点 |
| `XSkinCard._draw` | 99 处（`git grep -nE '[^[:alnum:]_]_draw[[:space:]]*\(' -- '*.gd'`） | 调用方 99 处逐处结论：仅在 `embed == true` 时改走 `_embed_body` 裁剪绘制，默认 `embed == false` 完全走原绘制分支 |
| `XSkinCard._body` | 33 处（`git grep -nE '[^[:alnum:]_]_body[[:space:]]*\(' -- '*.gd'`） | 调用方 33 处逐处结论：`_is_main_canvas(t)` 对 `t == self` 与原有判定等价，仅 `embed == true` 且首节贴顶时跳过多余首条分隔线 |
| `XTianqiStateTip.extract_hints` | 15 处（`git grep -nE '[^[:alnum:]_]extract_hints[[:space:]]*\(' -- '*.gd'`） | 调用方 15 处逐处结论：正则增补 `PushsubState`／`StartRomActPushState`／`StartRomEmePushState`／`HitTraitState` 与 `XTianqiGearCard._PUSH` 对齐，为所有含该类备注的装备补齐消歧提示状态，只增不减且全走 `effect_text != ""` 守卫，`xiyou_tianqi_state_text` 99/99 全过 |

## 本分支提交

- 6ea514318 T959：启封传送页掉落物详情面板重做
- f93dc1964 T959：补充交付单 luiluu_t959.md
- 281405a41 T959 返修：启封掉落列表防压掉率、补齐状态提示正则与交付截图
