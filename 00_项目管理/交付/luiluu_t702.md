# 交付：luiluu/t702

- 车道／工作者：小A（Neon＋high，P8）
- 状态：可合并

## 变更记录草稿

### 2026-12-05 【小A·未经审查】T702：西游档 142 天海麒麟星移植漏项与原版坏点修复、A1 AI 估伤、A2 旧档补发与 B3/B5 方案 A 配方（含 R1／R2 返修）（dev.待定）

- 依据：私密仓 `重制设定/西游档_天海麒麟星移植盘点_v0.1.md`（T698）、`协作交接/核查报告/T698_cc核.md`、`协作交接/核查报告/T702_小o核.md`（R1／R2 返修）与 Kyo 12-05 事项 131 定案。
- 玩家可见：西游档 141～166 号 26 名角色自动战斗估伤不再被误压成 1%；142 号天海麒麟星的三誓联动（三教极元、人问／地问、圣剑三绝加段、天剑对人问／地问 +50%）、光环共享（黑暗正义、混沌之圆、进阶麒麟光环、御天光环覆盖全 14 元素、麒麟啸风甲光环）、专武神圣增伤与 W74/W75 升级链（方案 A 图纸与打造配方 463/464，保留 W73 原版最大法力倍率）、法宝「般若」全属性 ×120%、战甲珠宝配方 460/462（方案 A）与去红魔套装串号、45 级被动「麒麟*天诛」魔攻增益、神农琉璃功 9→10→11 层（含老档锁死／双叠自愈）、142 首位专属领袖技能（独立于全队共享光环 10102）、踏水无痕 35% 再动、除魔值上限与互斥、深渊战甲掉落提示均恢复正常；小爱莉旧档补发（含普通仓／星级仓查重）已移植；天启篇零影响。
- 新增核心模块：`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/qilinxing.gd`（`XQilinxing`，含 `.gd.uid`）。
- 仅西游档生效（`XState.current != null and not XTianqi.active(XState.current)`），不改 `modes/xiyou/generated/db/*.json` 冻结源生成物与共享 `XDB.table` 原表；所有回退开关（`XQilinxing.ENABLED`、`XQilinxing.GAP_BACKFILL`、`XSmartAI.FIX_IMPORTED_AI_BALANCE`）均纳入 `XCanglong.original_data()`，原版参照测试零影响。
- 逐项落地摘要（含 R1 返修）：
  - **A1（Godot 独有，含 R1 P2-3）**：`modes/xiyou/battle/smart_ai.gd` 第 765～767 行西游档 141～166 估伤去掉 v0.28 的 `×0.01` 残留，按原版 `Codex_SmartBattleAI.js:213` 改读 `XImportedBalance.outgoing_rate(a)`（v0.36 起返回 1.0），且显式限定 `not XTianqi.active(XState.current)`，保证天启篇档即使关闭新 AI 开关（`o_tianqi_smart_ai = false`）也保持原有回退值、不被放大 100 倍（`tests/xiyou_tianqi_smart_ai.gd` 已完全还原至基线无改动）；回退开关 `XSmartAI.FIX_IMPORTED_AI_BALANCE = false`。
  - **A2（Godot 独有，含 R1 P2-1／P2-2）**：完整移植原版 `installTransplantGapBackfillRuntime.js`（64 行）到 `XQilinxing.on_new_game`／`backfill`（`XState.new_game`、`XState.new_game_blank`、`XState.from_dict`），仅西游档生效：
    - R1 P2-2：`XState.new_game_blank(is_tianqi := false)` 增加天启篇标记，`XTianqi.start_new_game` 传 `true`，天启篇正常开局不再写入 `flags._transplantGapBackfill`；
    - R1 P2-1：`_owns_base_gear` 除背包与角色穿戴外，同步查普通仓库（`s.warehouses`）与星级仓库（`XStarWarehouse.gear()`），已有装备不再重复补发；
    - 回退开关 `XQilinxing.GAP_BACKFILL = false`。
  - **A3（不可达死图）**：原版 `Map216 深渊:无为深渊` 全库无入口可达，按盘点结论只登记不转入。
  - **B1（三誓空号与孤儿状态）**：`Skills[10098/10099/10100]` 动作序列将空技 `7409/7406/7394` 接通至 `10111 儒风道极燃佛光`、`10108 天问三誓`、`hasArmor($dataArmors[135]) || _skills.includes(10592)`，空状态 `2486~2488/2499~2500` 接通至 `States[2733~2737]`；`States[2733/2735/2737]` 将误写在状态的 `passiveELUP/passivePBST` 转成 `yep.elementAmplify["1".."9"] = 0.5` 与 `traits`（`code=21 dataId=4×1.05, 3×1.2, 5×1.2`）；`2733~2737` 补 `<Cannot Remove>`；`XActorDamageHooks` 挂入 `XQilinxing.damage_ops`，天剑 `10100` 对仅携带人问 `2734` 的目标补 ×1.5（双状态不叠成 ×2.25）。孤儿副本 `10508~10511 / 10549` 保持闲置不动。
  - **B2（光环／战甲共享空号，含 R1 P2-5）**：`10102→10102`、`10105→10105`、`10616~10619→10616~10619`；`Armor 134 御天麒麟` 接 `Skill 4892 麒麟啸风甲*御天光环`，补 `<ShareSkill:4892>` 与缺失技能层标签，并补齐空状态 `State 2291`（回血／蓝／TP +50%，固定减伤 18000 按 R1 P2-5 补齐元素 `1..9` 与 `11..15` 共 14 系）；`Armor 133/7989 麒麟啸风甲` 接 1 阶 `10616 麒麟光环`。
  - **B3（专武坏点与方案 A 升级链，含 R1 P1-1）**：
    - R1 P1-1：恢复 `Weapons[73]` 原版最大法力倍率特性 `code=21 dataId=1 value=0.5`（新件与既有件同步均保持原版，不删原倍率）；`Weapons[73/74/75]` 补齐漏写的 `<Element Amplify 8: +150% / +200% / +250%>`，既有装备实例读档与星级仓库存取双向同步（按差值保留宝珠／词缀／强化／符文之语叠加）；`W73` 爆／终伤 100% 倍率不动；
    - Kyo 12-05 方案 A（仅西游档）：表外新增图纸道具 `3501 配方:麒麟对剑*极`、`3502 配方:麒麟对剑*星`（分别经 `E584` 暗悟空／`E601` 心月嘤按方案 A 掉落，使用触发 `CE 1298/1299`）；`CE 1298/1299` 改学 `463/464`；`XCrafting` 仅西游档暴露打造配方 `463`（`W73×1 + 不朽结晶 236×50 → W74`）与 `464`（`W74×1 + 不朽灵魂 640×50 → W75`）。
  - **B4（法宝 49 与铁匠 0 价）**：`State 2498` 补 8 维 `×1.2`，并参照全库法宝将 8 维 `×1.2` 写入西游档 `Armor 49.traits`、移除 `<Passive State: 2498>` 避免战力双算，既有实例双向同步；`Map132 EV12` 铁匠 20 处 0 价按 Kyo 定案保持原样不动；废拷贝 `Armor 3834` 不动。
  - **B5（套装 201 串号与方案 A 配方 460/462）**：`Armors[133/134/135/7989]` 去掉 `<Equip Suit: 201>` 与 `equipment.suits` 中的 `201`，既有实例双向同步；按 Kyo 12-05 方案 A 在 `XCrafting` 仅西游档补齐珠宝配方 `460`（`Armor 7989×1 + 人道意志碎片 2530×200 + 锻造锤 2867×5 → Armor 134`）与 `462`（同材料 `→ Armor 135`），接通 `Item 3055/3056 → CE 9035/9036`。
  - **B6（`10107` 未闭合标签）**：补齐 `Skills[10107]` 备注第 5 行缺漏的 `>`，使 `<StartPushState2587: 100%>` 正常解析，开战同时挂上 `State 2587` 与 `State 2588`，倍率 1.05 不动。
  - **B7（`CE 2500` 神农琉璃功与老档自愈）**：`Skill 10589` 改为 `occasion = 2`；`CE 2500` 9→10 层扣 3000 积分后重算 `v[752]`，10→11 层补独立入口并遗忘 `10589`（不再锁死、不再少扣、不再双叠）；`XQilinxing.after_load` 自愈双持 `10589+10591`、解锁 `10589` 锁死老档、清理空号共享残留技能。
  - **B8（保留实效不动）**：`10098` 保持 `scope=2` 全体、`CE 9024/9025` 保持原追击逻辑不动。
  - **B9（领袖技能，含 R1 P2-4、R2 P2-6）**：不再复用 B2 全队共享的 `10102`；仅西游档表外新增首位专属领袖技 `Skill 19601`（克隆 `10101 领袖技能；黑暗正义`，挂 `<StartPushState19601: 100%>`）与仅战斗生效状态 `State 19601`（8 维 `×1.05`、爆伤 `+25%`、`<Cannot Remove>`、`removeAtBattleEnd = true`），由 `XLeadActor.skill_of(142)` 返回 `19601`；142 在首位时全队习得 `19601`（`learners` 非空），换至非首位即撤销 `19601` 且不影响 B2 全队共享的 `10102`。
    - R2 P2-6（文字与展示，仅西游档）：`XQilinxing._patch_lead_display` 统一调整 `Skill 10101` 与表外 `Skill 19601` 的说明卡文案，保留原风味句「黑暗之中的正义，罪业吾负，只为天下靖平。」，去掉歧义首位句与「为减少卡顿」行，将效果行改为「天海麒麟星位于出战首位时，出战成员爆伤 +25%、全属性 +5%，仅在战斗中生效。」（142 与队友看到的说明均写明首位条件为天海麒麟星）；`XSkillScene.entries()` 接入 `XQilinxing.hide_in_skill_list(a, s)`，142 已有 `10101` 且居首位领到 `19601` 时技能页隐藏重复的 `19601` 只列一条（1 级未学 `10101` 时仍展示 `19601`，队友仅显示 `19601`，天启篇与关开关零影响）。
  - **B10／B11／B13（含小o 核文字审）**：`XActor.action_plus_set` 为 142 的 `10104 踏水无痕` 补回被覆盖的 `0.35` 再动；`CE 9039` 补第 1 段 142 在队判、上限改严格 `< 120/240/290`、三段互斥；`CE 1438` 提示去掉 `$gameVariables.value(7989)` 误读及多余半角空格，改为 `'获得了麒麟啸风甲！'`。

## 修前 vs 修后强度量数（R1／R2 恢复 W73 MMP×0.5 后实测，含完整首位样本；定锚另有 T711，本单未压数）

- **测试口径**：西游档 70 级 142 天海麒麟星（`W73 麒麟对剑` 保留原版 `MMP×0.5` + `A49 般若` + `A135 冥地麒麟` + 神农 10 层 `10589` + `10590` + 除魔值 `v[1540]=120`）+ 队友 1 号狗逍遥，目标 `Troop 470` 暗悟空（256 亿血高防木桩，无暴击预览 `XDamage.preview_hit` × 动作序列实际段数；天剑后置项为人剑→地剑挂上三教极元 2733/2735 与人问 2734/地问 2736 后的单段 × 段数）。「修后非首位」仅刷新 `XSkillShare.refresh`（不含 B9 首位领袖态）；「修后完整首位」经 `XPartySkills.finish` 激活 142 首位专属领袖态 `State 19601`（全属性 `×1.05`、爆伤 `+25%`）。

| 指标 | 修前（`ENABLED=false`） | 修后非首位（不含 B9） | 修后完整首位（142 首位含 B9） | 完整首位／修前 | 主要贡献项 |
| --- | ---: | ---: | ---: | ---: | --- |
| 142 自身最大法力 MMP | 66,902 | 72,848（1.09×） | 74,335 | 1.11× | B4 般若 ×1.2 + B9 首位 `State 19601` ×1.05（保留 W73 原版 MMP×0.5） |
| 142 自身魔攻 MAT | 2,704 | 3,605（1.33×） | 3,734 | 1.38× | B4 般若 ×1.2 + B6 `10107` 2587 ×1.05 + B9 `19601` ×1.05 |
| 队友 1 号最大生命 MHP | 6,016 | 9,024（1.50×） | 9,325 | 1.55× | B2 `10102` 共享 `State 2584` MHP×1.5 + B9 `19601` ×1.05 |
| 队友 1 号物防 DEF | 288 | 446（1.55×） | 461 | 1.60× | B2 `10105` 共享 `State 2586` DEF×1.5 + `2584` ×1.05 + B9 `19601` ×1.05 |
| 队友 1 号暴伤加成 `critHarmRi` | +70% | +95%（+25pp） | +120%（较非首位再 +25pp） | +50pp | B2 `10102` `2584` +25pp，首位 B9 `19601` 再 +25 个百分点 |
| 人剑 `10098`（单段 × 段数） | 40.12M × 3 = 120.35M | 46.34M × 7 = 324.35M（2.70×） | 47.72M × 7 = 334.07M | 2.78× | B1 10108(+1段)+10592(+3段)、B4/B6/B9 面板 |
| 地剑 `10099`（单段 × 段数） | 41.40M × 3 = 124.21M | 48.01M × 7 = 336.10M（2.71×） | 49.48M × 7 = 346.37M | 2.79× | 同上 |
| 天剑 `10100`（人地剑后，单段 × 段数） | 60.23M × 5 = 301.16M | 275.88M × 7 = 1,931.14M（6.41×） | 284.18M × 7 = 1,989.25M | 6.61× | B3 W73 神圣 +150%、B1 10592(+2段)+三教极元+人/地问 ×1.5 + B9 面板 |
| **三连一套估伤总计** | **545.73M** | **2,591.59M（4.75×）** | **2,669.69M（26.70 亿）** | **4.89×** | 精确值：修前 `545,726,469` → 非首位 `2,591,594,656` → 完整首位 `2,669,685,851`（定锚归 T711） |

> 另注：B2 修好光环共享后，同队队友亦吃到 `State 2584`、`State 2586`、进阶 `10616~10619` 与 `Armor 134` 御天光环 `4892/2291`；142 置首位时全队另吃首位专属领袖态 `State 19601`（全属性 ×1.05、队友爆伤再 +25 个百分点，达 `+120%`）。强度锚定按协调分工归 T711 处理。

## 交接板

- 下一步：R2 复核通过后由总装合并本分支；修后西游档强度锚定由 T711 承接。
- 用户试玩说明：西游档 142 天海麒麟星三誓连招、全系光环共享、首位专属领袖技能（技能页不重复显示、双方说明均写明首位条件）、专武神圣增伤与 W74/W75 升级链、法宝般若 ×120%、战甲珠宝配方 460/462、麒麟*天诛、神农琉璃功 9→11 层（老档锁死／双叠自愈）、除魔值、自动战斗 AI 与旧档小爱莉补发（含双仓查重）均已修复，天启篇不受影响。
- 需要用户决定（要 Kyo 定）：无（B3 W74/W75 升级链与 B5 战甲配方 460/462 已按 Kyo 12-05 方案 A 并入本单落地；强度锚定另归 T711）。

## 进度账

- 西游档角色移植补漏：142 天海麒麟星 A 类（A1/A2/A3）、B 类确证坏点、Kyo 12-05 方案 A 两项配方、小o 核 R1（P1-1、P2-1～P2-5、CE 1438 文案）与 R2（P2-6 首位领袖技能展示与说明卡文案、完整首位样本）全部闭环，天启篇零影响。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDB.rec` / `XDB._rec_xiyou` | 3481 处（`git grep -nE '[^[:alnum:]_]rec[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 3481 处逐处结论：仅在 `XQilinxing.xiyou_save_on()`（西游档且非天启篇且开关开）且命中 `touches()`（含 `Enemies 584/601`、`CE 1298/1299`）或表外 `has_out_rec()`（`Skills/States 19601`、`Items 3501/3502`）时返回缓存副本；无存档、天启篇、非 142 条目全部原样返回；`xiyou_t574_lag` 44/44 快慢双路 0 差 |
| `XState.new_game` | 747 处（`git grep -nE '[^[:alnum:]_]new_game[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 747 处逐处结论：仅在西游档新开局写入 `flags._transplantGapBackfill = 1`，天启篇与回退开关关时跳过，不影响既有流程 |
| `XState.new_game_blank` | 393 处（`git grep -nE '[^[:alnum:]_]new_game_blank[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 393 处逐处结论：新增可选参数 `is_tianqi := false`（默认与原有调用完全兼容），仅非天启篇新局写补发标记；`XTianqi.start_new_game` 传 `true`，天启篇开局不写西游补发标记 |
| `XTianqi.start_new_game` | 205 处（`git grep -nE '[^[:alnum:]_]start_new_game[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 205 处逐处结论：改调 `XState.new_game_blank(true)`，仅避免天启篇开局被写入西游补发标记 `flags._transplantGapBackfill`，其余开局流程完全不变 |
| `XState.from_dict` | 255 处（`git grep -nE '[^[:alnum:]_]from_dict[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 255 处逐处结论：末尾在 `XXiyouNerf.after_load` 后追加 `XQilinxing.after_load(s)`，天启篇只做只读守卫（或把跨档装备还原原版），西游档幂等执行 A2 补发（含普通仓／星级仓查重）、CE 2500 老档自愈与既有装备双向同步 |
| `XCrafting.recipes` | 12 处（`git grep -nE '[^[:alnum:]_]recipes[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 12 处逐处结论：仅在 `XQilinxing.xiyou_save_on()` 时于 458 条原表后追加方案 A 配方 `460/462/463/464`；无存档、天启篇或关开关时原样返回 458 条，`xiyou_crafting` 49/49 全通过 |
| `XCrafting.recipe` | 27 处（`git grep -nE '[^[:alnum:]_]recipe[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 27 处逐处结论：1～458 仍按原下标直取，超界号仅在 `XQilinxing.xiyou_save_on()` 时查 `extra_recipe(id)` 返回 `460/462/463/464`，无存档、天启篇与关开关时返回 `{}` |
| `XActor.action_plus_set` | 60 处（`git grep -nE '[^[:alnum:]_]action_plus_set[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 60 处逐处结论：仅西游档 142 且已学 `10104` 时追加 `0.35`，其余角色与天启篇零变化 |
| `XActor._skills_switches` | 2 处（`git grep -nE '[^[:alnum:]_]_skills_switches[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 2 处逐处结论：仅增 1 位 `XQilinxing.ENABLED` 纳入缓存失效键，切换开关即刻失效不留脏缓存 |
| `XBattler._states_memo_xiyou_tag` | 2 处（`git grep -nE '[^[:alnum:]_]_states_memo_xiyou_tag[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 2 处逐处结论：增 bit 4 反映 `XQilinxing.xiyou_save_on()`，天启篇恒 0 |
| `XCanglong.original_data` | 49 处（`git grep -nE '[^[:alnum:]_]original_data[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 49 处逐处结论：同步关闭 `XQilinxing.ENABLED`、`GAP_BACKFILL` 与 `XSmartAI.FIX_IMPORTED_AI_BALANCE` 并清缓存，确保原版参照测试回到冻结源数据 |
| `XStarWarehouse.deposit_gear` / `withdraw_gear` | 44 处 / 28 处（`git grep -nE '[^[:alnum:]_](deposit_gear\|withdraw_gear)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 44 / 28 处逐处结论：仅对 `W73/74/75`、`A49/133/134/135/7989` 双向同步并带事务回滚快照，`xiyou_star_warehouse` 99/99 全通过 |
| `XSmartAI._safe_damage` / `FIX_IMPORTED_AI_BALANCE` | 16 处（`git grep -nE '[^[:alnum:]_]_safe_damage[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 16 处逐处结论：仅西游档（`not XTianqi.active(XState.current)`）141～166 伤害技由硬编码 `0.01` 改为 `XImportedBalance.outgoing_rate(a)`；天启篇无论新 AI 开关开或关均不受影响，`xiyou_smart_ai` 5355/5355、`xiyou_tianqi_smart_ai` 95/95 全通过 |
| `XLeadActor.skill_of` | 13 处（`git grep -nE '[^[:alnum:]_]skill_of[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 13 处逐处结论：原 `Star_LeadActor` 表查不到时，仅西游档 142 返回首位专属技 `19601`（不复用 `10102`），其余角色与天启篇仍返回 0，`xiyou_party_skills` 214/214 全通过 |
| `XActorDamageHooks.module_parts` | 4 处（`git grep -nE '[^[:alnum:]_]module_parts[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 4 处逐处结论：挂于末段返回数组不改段数与 `MODULE_TAGS`/`REST_TAGS`，仅西游档 142 天剑打仅带人问 `2734` 目标时返回 `finalMultiplier ×1.5`，天启篇恒空 |
| `XSkillScene.entries` | 139 处（`git grep -nE '[^[:alnum:]_]entries[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 139 处（其中 `XSkillScene`／`XSkinSkillPage` 技能页调用 10 处）逐处结论：仅在 `XQilinxing.xiyou_save_on()` 且角色自身已学 `10101` 时隐藏重复的 `19601` 展示项；1 级 142、队友、非 142 角色与天启篇均不隐藏，`xiyou_skill_page` 39/39 与 `xiyou_t702_qilinxing` 147/147 全通过 |

## 实测与云端选测

- 本地专项与回归（全加 `--audio-driver Dummy`，临时 HOME，测试模式关，单开 Godot 且整机进程 ≤4）：
  - `res://tests/xiyou_t702_qilinxing.tscn`：147/147 通过（含 R1 P1-1／P2-1～P2-5、B3/B5 方案 A、R2 P2-6 首位去重与说明卡文案及完整首位样本）
  - `res://tests/xiyou_skill_page.tscn`：39/39 通过
  - `res://tests/xiyou_help_card.tscn`：1075/1075 通过
  - `res://tests/xiyou_t574_lag.tscn`：44/44 通过
  - `res://tests/xiyou_party_skills.tscn`：214/214 通过
  - R1 基线回归（本轮 R2 未触及对应文件）：`xiyou_tianqi_smart_ai` 95/95、`xiyou_crafting` 49/49、`xiyou_smart_ai` 5355/5355、`xiyou_tianqi_brand` 248/248、`xiyou_tianqi_t566` 20/20、`xiyou_star_warehouse` 99/99
- `--oracle` 与来源／空壳检查：
  - `03_再刷重制_Godot/03_转换工具/mv_oracle/guard_check.cjs`：16/16 通过
  - `03_再刷重制_Godot/03_转换工具/mv_oracle/boot_check.cjs`：`db: true, plugins: 165, modulesFailed: [], errors: [], version: v0.62.12`
  - `03_再刷重制_Godot/03_转换工具/验证西游来源.py`：`inputs: 3435, runtimeInputs: 411, outputs: 3601, issues: []`
  - `03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（99 个脚本，1006 个函数都有）
- 云端选测：
  - R2（提交 `3dcf778c4`，基准 `1772efbf5c`，run `https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47501585487`）：**29/29 全通过（1 片，最长一片 9.8 分钟）**。
  - R1（提交 `e3d11e6d8`，run `https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47495164846`）：**861/861 全通过（16 片全部 success，最长一片 18.6 分钟）**。
  - 首轮历史：run `47474498319`（`e4028bede`，854/857）→ run `47477384958`（`14e9c8ce1`，857/857）。

## 本分支提交

- `e4028bede` T702：西游档 142 天海麒麟星移植漏项与原版坏点修复、A1 AI 估伤与 A2 旧档补发（dev.待定）
- `14e9c8ce1` T702：修复云端选测 3 处回归（空补发不写 flags、t566 放行西游档 2733、smart_ai 适配 A1 修复）（dev.待定）
- `809d6c4bb` T702：交付单入仓（云端 47477384958 857/857 全绿、修前修后量数、待 Kyo 定）（dev.待定）
- `e3d11e6d8` T702 R1：修齐小o核 P1-1/P2-1..5 与 CE 1438 文案，补 B3/B5 方案 A 图纸与配方（dev.待定）
- `1772efbf5` T702 R1：更新交付单（小o核 6 项返修、方案 A 配方、云端 47495164846 861/861 全绿）（dev.待定）
- `3dcf778c4` T702 R2：修齐小o复核 P2-6（首位领袖技能去重与说明卡文案）并补首位木桩基准（dev.待定）
