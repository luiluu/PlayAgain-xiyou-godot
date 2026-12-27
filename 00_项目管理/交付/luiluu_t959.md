# 交付：luiluu/t959

- 车道／工作者：B 界面／小A（gemini-4-neon＋high，T959）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·T959·未经审查】启封传送页掉落物详情面板重做与列表防压掉率（dev.待定）

- 玩家可见：启封存档下传送页掉落物详情改为不透明暗幕弹窗，顶栏固定展示图标、品质色名称、中文类型与需求等级及右上角独立两位小数掉率（极小正掉率统一显示 `<0.01%`），正文直接复用背包装备卡／物品卡／材料卡／技能书卡渲染并支持键盘、手柄、滚轮、触屏拖动滚动及点击带下划线状态名查看说明小弹窗（键盘／手柄切状态焦点时自动滚进可视区），底栏固定提示与关闭按钮；同页掉落列表按掉率精确留宽并对长名微缩／省略，消除名字压掉率与切数字问题；全局状态说明弹窗在启封档下改为 100% 不透明实底（不再透出底下文字），并去掉「必中」裸词误标及背景故事整段的状态词误标。
- 守卫与回退：掉落物详情新面板与掉落列表防压字均仅在 `XMapTransferScene.DETAIL_V2` 与 `XTianqi.active(XState.current)` 同时为真时启用；`DETAIL_V2 = false` 回退原 `_paint_detail` 与旧列表画法；状态弹窗不透明实底仅在 `XTianqi.active(XState.current)` 启用；非嵌入 `XSkinCard` 在西游档 870 组像素对照 0 差异、传送页西游档逐像素零变动。
- 实现：`modes/xiyou/ui/skin/skin_drop_detail.gd`（新增 `XSkinDropDetail`）、`modes/xiyou/ui/skin/skin_card.gd`（新增默认关闭的 `embed` 嵌入滚动模式；返修 1 恢复非嵌入 `va` 原取值点、嵌入状态焦点自动滚进可视区与可视区外点击屏蔽、跳过 `flavor`/`desc_only` 扫词、启封状态弹窗不透明实底）、`modes/xiyou/core/map_transfer.gd`（`drops` 附带只读 `raw_rate`、启封过滤无名空白记录、新增共用 `format_drop_rate`）、`modes/xiyou/core/tianqi_drop.gd`（`row_open` 在启封按记录无名过滤空白掉落）、`modes/xiyou/ui/map_transfer.gd`（接入新面板、多端交互与 `fit_drop_cell` 列表防压字并共用 `format_drop_rate`）、`modes/xiyou/core/tianqi_state_tip.gd`（补齐 `PushsubState` 等状态提示正则；`_STOP_NAMES` 增加「必中」并由 `_is_stop_hint_state_ref` 按上下文认真实状态引用、恢复技能 1014/2767/2358/2430 可点词）、`modes/xiyou/core/tianqi_gear_card.gd` 与 `modes/xiyou/ui/skin/skin_gear_detail.gd`（标记 `flavor` 行并跳过状态词扫描）。
- 验证：`xiyou_t959_drop_detail` 55/55（无窗口；含启封无空名掉落行、打敌人 960 不进包空名物品、西游档不动、技能 1014/2767/2358/2430 可点词恢复与 5343/5344 不误标；带窗口 57/57 含状态弹窗不透、背包／战斗实拍与西游档逐像素 diff=0）、870 组西游档 `XSkinCard` 逐像素对照 vs `e651d8716` 0/870 差异（反证 1 挪回后移 `va` 出现 30/870 差异）、`xiyou_transfer` 53/53、`xiyou_transfer_touch` 12/12、`xiyou_ui_skin_4b` 123/123、`xiyou_tianqi_gear_card` 138/138、`xiyou_tianqi_state_text` 99/99、`xiyou_tianqi_skill_category` 77/77；`语法检查.py` 0 问题（1775 个 `.gd`）；`发行空壳.py check` 通过（161 个脚本，1763 个函数都有）。
- 云端：没跑云端（派单明确要求「只跑专项和直接相关几场，不推云端」，留给合批）。

## 交接板

- 下一步：送核查后合并进启封合批分支。
- 用户试玩说明：启封档打开地图传送 → 选地图 → 掉落列表（长名不再压掉率）→ 点击或确定查看掉落物详情，可滚动查看完整词条并点击带下划线状态名看状态说明。
- 需要用户决定：无

## 进度账

- 传送页掉落物详情重做（T959，含返修 1、返修 2）：0% → 100%，P2-1／P2-2／P2-3／P3-1、启封状态弹窗不透明及返修 2 收尾三件均已修完，30 张入仓截图、870 组西游卡像素零差、3 条反证与全部本地测试全绿。

## 返修 2 收尾三件闭环

1. **启封过滤无名空白掉落（按「没有名字的记录」判断，不写死编号，西游档不动）**：
   - 修复：`XTianqiDrop.row_open` 与 `XMapTransfer.drops` 在 `XTianqi.active(s)` 下均检查目标记录名字是否为空，空名记录一律跳过——掉落面板不显示、实战 `drop_chances` 也不掷骰不入包；西游档路径不动。
   - 断言：`r2_1_panel_no_empty_name_drops`、`r2_1_battle_960_no_empty_drop_in_bag`、`r2_1_xiyou_unchanged_960` 验证启封全库面板零空名行、打敌人 960 不进包空名物品、西游档 960 保持原样。
2. **恢复技能 1014、2767、2358、2430 可点词＋全技能扫描**：
   - 修复：`XTianqiStateTip.find_spans` 改为调用 `_is_stop_hint_state_ref`，对 `hints`（词条库真实关联状态）里落在通用停用词表的词，允许任意成对引号（`「」`/`『』`/`“”`/`""`/`‘’`/`''`）、紧接「状态／效果」或受施加词引导且词边界清晰的状态引用；同时继续拦截武器 1659 普攻裸词「必中」与属性词误标。
   - 全技能扫一遍（`e651d8716` 改前 vs 改后，原表与启封运行时均扫）：技能 1014（`2:防御`）、2767（`527:必中`）、2358（`235:防御`）、2430（`235:防御`）全部恢复；**改动前后可点词少了的仅 2 个技能**（均为去误标）：
     - `5343 书阁`：去掉「暴击率-50%」里把「暴击」误标成状态 `931`；
     - `5344 白玄`：去掉「暴击率 +100%」里把「暴击」误标成状态 `932`。
     - （注：启封运行时另有一招 `4680 心法:天魔法` 的「眩晕」由全局兜底状态 `29` 改指本招精确状态 `742`，可点词数量未减少。）
3. **交付单修正**：下文返修 1 第 2 条已改为实情（返修 1 时尚未过滤空名项，返修 2 已补过滤）并删去全部内部精确掉率数字。

## 返修 1 逐条闭环与反证记录

1. **P2-1（`skin_card.gd:1154` 非嵌入卡 `va` 恢复原取值点 + 反证 1）**：
   - 修复：非嵌入分支（`not skip_top_div`）恢复在 `y += 6 / 4` 之前取 `va = _vis(y, SECTION_H if has_title else 12.0)`，与 `e651d8716` 完全一致。
   - 实测：西游档 5 张卡（3 件装备：`weapon:4002`、`armor:480`、`weapon:1415` ＋ 2 本技能书：`item:25`、`item:26`）× 174 组（30 牌高＋144 展开滚动位）共 **870 组**与 `e651d8716` 逐像素对照，差异 **0 / 870**；专项 `p2_1_xiyou_card_va_at_divider_y` 亦通过。
   - 反证 1：同一 870 组脚本仅把 `va` 挪回 `y += 6 / 4` 之后（返修前写法），差异立刻升至 **30 / 870**。
2. **P2-2（极小掉率 `<0.01%` 共用函数、算成 0 原因排查 + 反证 2）**：
   - 修复：`XMapTransfer.drops` 保留原 `d.rate` 不动、追加只读 `d.raw_rate`（未舍入百分数），新增共用 `XMapTransfer.format_drop_rate(d)`，在 `raw_rate > 0.0 and rate < 0.005` 时返回 `"<0.01%"`；掉落列表 `XMapTransferScene.fit_drop_cell` 与详情面板 `XSkinDropDetail.build_model` 均走该函数。未改动任何实际掉落几率。
   - **算成 0 的原因排查（全部本该能掉，无「启封不掉却列在列表」的项；内部精确掉率按公开仓规矩省略）**：全库 90 张图启封逐条扫描，`raw_rate <= 0.0` 为 **0 条**；此前 `d.rate == 0.0` 的条目均有正原表掉率且启封实战正常掷骰，仅因 `XMapTransfer.drops` 按 3 位百分数取整将极小正掉率舍成了 `0.0`：
     - **四种兑换券额外行**：`肝帝积分兑换券·初级/中级/高级/究级`（`Item 1635..1638`）在洪荒与外界之影怪（`Enemies 940..983`）上除基础行外，另在 `<Enemy Drops>` 配了多条极低概率额外掉落行，经不垫底规则算出均为极小正数、被取整舍为 `0.0`。
     - **其余极小正掉率条目**：`人道意志碎片`（`Item 2530`）、`佛骨舍利`／`魔骨舍利`（`Item 1873/1874`）、`嘤族之光的寒冰巨剑`（`Weapon 1913`）的极低概率行，现列表与详情统一显示 `<0.01%`。另敌人 960 原表有一条空名空白记录 `Item 2878`（返修 1 时传送列表会露出只有掉率无名字的一格、实战掉出亦会进包空名物品；**返修 2 已在启封按「无名记录」统一过滤，面板不显示、实战不给，西游档不动**）。
   - 反证 2（`p2_2_counterproof_tiny_vs_old_fmt`）：旧格式 `"%.2f%%" % rate` 对极小正掉率测试样例均输出 `"0.00%"`，而 `format_drop_rate` 输出 `"<0.01%"`；真 0 才输出 `"0.00%"`。
3. **P2-3（键盘／手柄选状态词自动滚进可视区）**：
   - 修复：`_draw_embed` 收集整张卡全部状态热区（硬件 `clip_contents` 负责裁剪），`focus_state`／`step_state_focus` 调用 `_scroll_state_focus_into_view` 自动滚动并同步平移命中框；`_pick_state_hit` 在嵌入模式下屏蔽可视区外点击，取消退出焦点同步重绘 `_embed_body`。
   - 实测：极光剑一在 `scroll==0` 按 `I` 步进至底部「无轩」（774）自动滚进可视区且确定可弹说明，绕回首项自动滚回顶部；手柄 `R3`＋反向步进同样滚进可视区。
4. **P3-1（两处误标清理、背景故事整段不标点词 + 反证 4）**：
   - 修复：`XTianqiStateTip._STOP_NAMES` 加入「必中」，`find_spans` 对在止词表中的 hint 词仅在 `「...」`／`『...』` 引号内匹配（消除武器 1659 普攻行裸词「必中」误标，保留开场行「必中」）；`XSkinCard._body` 跳过 `flavor`/`desc_only` 节扫词，`XTianqiGearCard.flat_rows` 为背景故事行打标 `"flavor": true` 且 `XSkinGearDetail._draw_body` 同步跳过，消除武器 1415／1498 及全库背景故事状态词误标。
   - 反证 4（`p3_1_counterproof_flavor_would_hit`＋`p3_1_w1659_no_bare_bizhong`）：不跳过背景故事时 `find_spans("这把宝剑所指之处便会降下神怒！", [248])` 会命中 248；跳过后 1415／1498 在掉落卡与展开页均仅保留开场效果 1 处命中。1659 仅带引号的 `「必中」` 命中 1 次、普攻裸词 0 次。
5. **状态说明弹窗启封底不透（西游档不变）＋ 背包／战斗截图**：
   - 修复：`XSkinCard._draw_state_popup` 在 `XTianqi.active(XState.current)` 下绘制 100% 不透明实底 `Color(0.098, 0.090, 0.088, 1.0)`（保留投影与边框）；西游档不绘制该层，保持原样。
   - 实测：`p5_tianqi_state_popup_opaque` 启封弹窗背后黑白切换内部像素 diff=0，`p5_xiyou_state_popup_unchanged` 西游档 diff>500；已补背包（`pc_08_背包状态弹窗.jpg`）与战斗（`pc_09_战斗状态弹窗.jpg`）实拍。
6. **`tests/` 旧词排查**：全搜 `0.00%`、`fit_drop_cell`、`魔刀-地域烙印`、`神怒宝剑`、`_draw_state_popup`、`focus_state`、`draw_float_s3`，除本专项外无旧测试引用受影响。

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

- 改前改后并排：`00_项目管理/交付截图/luiluu_t959/对比_改前改后_游侠将军护手.jpg`、`00_项目管理/交付截图/luiluu_t959/对比_改前改后_极光剑一.jpg`
- 掉落列表防压掉率：`00_项目管理/交付截图/luiluu_t959/pc_00_列表_五层防重叠.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_00b_列表_四层防重叠.jpg`、`00_项目管理/交付截图/luiluu_t959/mobile_00_列表_五层防重叠.jpg`
- 状态名点击弹窗（启封不透明实底：掉落详情／背包／战斗）：`00_项目管理/交付截图/luiluu_t959/pc_02b_状态弹窗_陨星.jpg`、`00_项目管理/交付截图/luiluu_t959/mobile_02b_状态弹窗_陨星.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_08_背包状态弹窗.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_09_战斗状态弹窗.jpg`
- 极小掉率 `<0.01%` 列表与详情统一展示：`00_项目管理/交付截图/luiluu_t959/pc_10a_极小掉率列表_肝帝之地.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_10_极小掉率_人道意志碎片.jpg`
- 电脑 1280×720 全套：`00_项目管理/交付截图/luiluu_t959/pc_01_短内容_掩面帽.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_02_最长内容_极光剑一.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_02_最长内容_极光剑一_滚到底.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_03_武器_风后奇门.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_04_防具_游侠将军护手.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_04b_防具特效_游戏王的嘴炮.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_05_材料_狼神毛皮.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_06_物品_止血草.jpg`、`00_项目管理/交付截图/luiluu_t959/pc_07_技能书_暴风雪.jpg`
- 手机横屏 2340×1080 全套：`00_项目管理/交付截图/luiluu_t959/mobile_01_短内容_掩面帽.jpg`、`00_项目管理/交付截图/luiluu_t959/mobile_02_最长内容_极光剑一.jpg`、`00_项目管理/交付截图/luiluu_t959/mobile_02_最长内容_极光剑一_滚到底.jpg`、`00_项目管理/交付截图/luiluu_t959/mobile_03_武器_风后奇门.jpg`、`00_项目管理/交付截图/luiluu_t959/mobile_04_防具_游侠将军护手.jpg`、`00_项目管理/交付截图/luiluu_t959/mobile_04b_防具特效_游戏王的嘴炮.jpg`、`00_项目管理/交付截图/luiluu_t959/mobile_05_材料_狼神毛皮.jpg`、`00_项目管理/交付截图/luiluu_t959/mobile_06_物品_止血草.jpg`、`00_项目管理/交付截图/luiluu_t959/mobile_07_技能书_暴风雪.jpg`
- 西游档像素零变动确认：`00_项目管理/交付截图/luiluu_t959/xiyou_unchanged_1280x720.jpg`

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
| `XSkinCard.focus_state` | 8 处（`git grep -nE '[^[:alnum:]_]focus_state[[:space:]]*\(' -- '*.gd'`） | 调用方 8 处逐处结论：仅 `embed == true` 时将选中状态词滚进可视区，`_embed_body != null and _embed_body.visible` 时重绘 `_embed_body`，非嵌入调用方零变动 |
| `XSkinCard.step_state_focus` | 4 处（`git grep -nE '[^[:alnum:]_]step_state_focus[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：同上，仅 `embed == true` 触发自动滚进可视区，不影响现有焦点 |
| `XSkinCard._draw` | 99 处（`git grep -nE '[^[:alnum:]_]_draw[[:space:]]*\(' -- '*.gd'`） | 调用方 99 处逐处结论：仅在 `embed == true` 时改走 `_embed_body` 裁剪绘制，默认 `embed == false` 完全走原绘制分支 |
| `XSkinCard._body` | 35 处（`git grep -nE '[^[:alnum:]_]_body[[:space:]]*\(' -- '*.gd'`） | 调用方 35 处逐处结论：非嵌入分支 `va` 恢复在 `+6/4` 之前取值（870 组西游档像素 0 差）；仅 `embed == true` 首节贴顶跳首条分隔线；`flavor`/`desc_only` 整段跳过状态词扫描 |
| `XSkinCard._draw_state_popup` | 1 处（`git grep -nE '[^[:alnum:]_]_draw_state_popup[[:space:]]*\(' -- '*.gd'`） | 调用方 1 处逐处结论：仅 `XTianqi.active(XState.current)` 下叠加 100% 不透明实底（背包／战斗／掉落详情全局生效），西游档保持原 `draw_float_s3` 不变 |
| `XSkinCard._pick_state_hit` | 8 处（`git grep -nE '[^[:alnum:]_]_pick_state_hit[[:space:]]*\(' -- '*.gd'`） | 调用方 8 处逐处结论：仅 `embed == true` 时过滤可视区外坐标与热区，默认 `embed == false` 逻辑不变 |
| `XSkinCard._input` | 105 处（`git grep -nE '[^[:alnum:]_]_input[[:space:]]*\(' -- '*.gd'`） | 调用方 105 处逐处结论：状态焦点按 I／R3 及取消键统一经 `focus_state` 同步滚动与 `_embed_body` 重绘，非嵌入调用方等价 |
| `XMapTransfer.drops` | 47 处（`git grep -nE '[^[:alnum:]_]drops[[:space:]]*\(' -- '*.gd'`） | 调用方 47 处逐处结论：原有 `rate` 等字段与排序逻辑不变，仅追加只读字段 `raw_rate` 并在 `XTianqi.active(s)` 下过滤无名空白记录，西游档零变动 |
| `XTianqiDrop.row_open` | 6 处（`git grep -nE '[^[:alnum:]_]row_open[[:space:]]*\(' -- '*.gd'`） | 调用方 6 处逐处结论：仅在 `XTianqi.active(s)` 下对记录名为空的条目返回 `false`（面板不列、实战不掉），西游档恒走原分支零变动 |
| `XMapTransferScene.fit_drop_cell` | 4 处（`git grep -nE '[^[:alnum:]_]fit_drop_cell[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：兼容传 `Dictionary`（走 `XMapTransfer.format_drop_rate`）与原 `float`，仅启封 `_detail_v2_on()` 调用 |
| `XTianqiStateTip.extract_hints` | 15 处（`git grep -nE '[^[:alnum:]_]extract_hints[[:space:]]*\(' -- '*.gd'`） | 调用方 15 处逐处结论：正则增补 `PushsubState`／`StartRomActPushState`／`StartRomEmePushState`／`HitTraitState` 与 `XTianqiGearCard._PUSH` 对齐，全走 `effect_text != ""` 守卫，`xiyou_tianqi_state_text` 99/99 全过 |
| `XTianqiStateTip.find_spans` | 22 处（`git grep -nE '[^[:alnum:]_]find_spans[[:space:]]*\(' -- '*.gd'`） | 调用方 22 处逐处结论：止词表加入「必中」，`hints` 命中止词时经 `_is_stop_hint_state_ref` 按引号／「状态／效果」后缀／施加词边界判别，恢复 1014/2767/2358/2430 可点词并消除 1659 与 5343/5344 误标 |
| `XTianqiGearCard.flat_rows` | 4 处（`git grep -nE '[^[:alnum:]_]flat_rows[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：背景故事行追加可选 `"flavor": true` 标记，原 `text`/`color` 字段零改动 |
| `XSkinGearDetail._draw_body` | 8 处（`git grep -nE '[^[:alnum:]_]_draw_body[[:space:]]*\(' -- '*.gd'`） | 调用方 8 处逐处结论：遇 `bool(r.get("flavor", false))` 时跳过状态词扫描，其余行行为不变 |

## 本分支提交

- 6ea514318 T959：启封传送页掉落物详情面板重做
- f93dc1964 T959：补充交付单 luiluu_t959.md
- 281405a41 T959 返修：启封掉落列表防压掉率、补齐状态提示正则与交付截图
- e428bf2f9 T959：更新交付单（补齐四条核查对照表与入仓截图清单）
- f4595268b T959：交付单截图路径改仓根相对路径以通过交付自检
- 999ac6f6a T959 返修 1：西游卡零差、极小掉率<0.01%、焦点自动滚入、误标清理与启封不透弹窗
- 6539d50fc T959 返修 1：更新交付单 luiluu_t959.md（闭环、反证、零掉率排查与新增截图）
- ebc8c532f T959 返修 1：清理交付单暂停标记准备交付自检
- 76e6926f7 T959 返修 2：启封过滤无名空白掉落、恢复 1014/2767/2358/2430 技能可点词
