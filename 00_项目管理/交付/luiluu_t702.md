# 交付：luiluu/t702

- 车道／工作者：小A（Neon＋high，P8）
- 状态：可合并

## 变更记录草稿

### 2026-12-05 【小A·未经审查】T702：西游档 142 天海麒麟星移植漏项与原版坏点修复、A1 AI 估伤与 A2 旧档补发（dev.待定）

- 依据：私密仓 `重制设定/西游档_天海麒麟星移植盘点_v0.1.md`（T698）、`协作交接/核查报告/T698_cc核.md`、Kyo 12-05 事项 131 定案与协调器 4 处口径确认。
- 玩家可见：西游档 141～166 号 26 名角色自动战斗估伤不再被误压成 1%；142 号天海麒麟星的三誓联动（三教极元、人问／地问、圣剑三绝加段、天剑对人问／地问 +50%）、光环共享（黑暗正义、混沌之圆、进阶麒麟光环、御天光环、麒麟啸风甲光环）、专武神圣增伤与去扣半蓝、法宝「般若」全属性 ×120%、45 级被动「麒麟*天诛」魔攻增益、神农琉璃功 9→10→11 层（含老档锁死／双叠自愈）、领袖技能、踏水无痕 35% 再动、除魔值上限与互斥、深渊战甲掉落提示均恢复正常；小爱莉旧档补发（含原版同名补发模块）已移植；天启篇零影响。
- 新增核心模块：`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/qilinxing.gd`（`XQilinxing`，含 `.gd.uid`）。
- 仅西游档生效（`XState.current != null and not XTianqi.active(XState.current)`），不改 `modes/xiyou/generated/db/*.json` 冻结源生成物与共享 `XDB.table` 原表；所有回退开关（`XQilinxing.ENABLED`、`XQilinxing.GAP_BACKFILL`、`XSmartAI.FIX_IMPORTED_AI_BALANCE`）均纳入 `XCanglong.original_data()`，原版参照测试零影响。
- 逐项落地摘要：
  - **A1（Godot 独有）**：`modes/xiyou/battle/smart_ai.gd` 第 765 行西游档 141～166 估伤去掉 v0.28 的 `×0.01` 残留，按原版 `Codex_SmartBattleAI.js:213` 改读 `XImportedBalance.outgoing_rate(a)`（v0.36 起返回 1.0），26 人一起修；天启篇 `tq_on()` 不受影响；回退开关 `XSmartAI.FIX_IMPORTED_AI_BALANCE = false`。
  - **A2（Godot 独有）**：完整移植原版 `installTransplantGapBackfillRuntime.js`（64 行）到 `XQilinxing.on_new_game`／`backfill`（`XState.new_game`、`XState.new_game_blank`、`XState.from_dict`），仅西游档生效：新开档置 `flags._transplantGapBackfill = 1`；老档读档补发小爱莉（`self_switch(4,11,"A")`）的 `Armors[135, 134]`、已招募 151/154/159 专装 `W4000/W83/A128`、12 名移植角色 `1240/1241/1242/1244`、琴里 `10439 → 10621`，幂等不重复发；回退开关 `XQilinxing.GAP_BACKFILL = false`。
  - **A3（不可达死图）**：原版 `Map216 深渊:无为深渊` 全库无入口可达，按盘点结论只登记不转入。
  - **B1（三誓空号与孤儿状态）**：`Skills[10098/10099/10100]` 动作序列将空技 `7409/7406/7394` 接通至 `10111 儒风道极燃佛光`、`10108 天问三誓`、`hasArmor($dataArmors[135]) || _skills.includes(10592)`（兼顾 `Armor 135` 特性 43 赋予 `10592 圣剑三绝`），空状态 `2486~2488/2499~2500` 接通至 `States[2733~2737]`；`States[2733/2735/2737]` 原版将元素伤 +50%／魔攻 ×105%／双防 +20% 误写成 `XActor` 不从状态读的 `passiveELUP/passivePBST`，已按 `10111` 卡面意图转成 `yep.elementAmplify["1".."9"] = 0.5` 与 `traits`（`code=21 dataId=4×1.05, 3×1.2, 5×1.2`）；`2733~2737` 补 `<Cannot Remove>`；`XActorDamageHooks` 挂入 `XQilinxing.damage_ops`，天剑 `10100` 对仅携带人问 `2734` 的目标补 ×1.5（携带地问 `2736` 时已有 `code=11 dataId=8 value=1.5`，双状态不叠成 ×2.25）。孤儿副本 `10508~10511 / 10549` 保持闲置不动，保留 `10098~10100` 原技能号兼容老档与熟练度。
  - **B2（光环／战甲共享空号）**：`10102→10102`、`10105→10105`、`10616~10619→10616~10619`；`Armor 134 御天麒麟` 接库内现成的 `Skill 4892 麒麟啸风甲*御天光环`，给 `4892` 补 `<ShareSkill:4892>` 与卡面缺失的技能层标签（`passivePBST0/1:500`、`passivePBST6:1700`、`passiveAPLUS:10%`、`AgainUseAll:10%`、`SkillPass10098~10100:15%`），并补齐空状态 `State 2291`（回血／蓝／TP +50%、全系固定减伤 18000）；`Armor 133/7989 麒麟啸风甲` 原指空号 `7435` 且库内无独立原件，按卡面「特效:麒麟光环」意图接 1 阶 `10616 麒麟光环`。
  - **B3（专武坏点）**：`Weapons[73/74/75]` 补齐漏写的 `<Element Amplify 8: +150% / +200% / +250%>`；`W73` 去掉把最大法力腰斩的 `code=21 dataId=1 value=0.5`；`W73` 爆／终伤 100% 倍率不动；既有 `W73/74/75` 装备实例读档与星级仓库存取双向同步（按差值保留宝珠／词缀／强化／符文之语叠加）。`W74/W75` 升级图纸与配方材料原库无依据，不自行新增，见「需要用户决定」。
  - **B4（法宝 49 与铁匠 0 价）**：`State 2498` 补 8 维 `code=21 dataId=0..7 value=1.2`；因 `XActor` 不解析装备的 `<Passive State>`，参照全库法宝（A77～A140 等）将 8 维 `×1.2` 写入西游档 `Armor 49.traits` 并移除 `<Passive State: 2498>`（避免 `XPower` 战力评分双算），既有 `Armor 49` 实例读档与星级仓库存取双向同步。`Map132 EV12` 铁匠 20 处 0 价按 Kyo 定案保持原样不动；每级成长 +20 不调；废拷贝 `Armor 3834` 不动。
  - **B5（套装 201 串号与配方 460/462）**：`Armors[133/134/135/7989]` 去掉 `<Equip Suit: 201>` 与 `equipment.suits` 中的 `201`，不再串入红魔套装，既有实例双向同步；`Item 3055/3056 → CE 9035/9036` 指向的越界配方 `460/462` 因原库缺材料清单，不自行新增，见「需要用户决定」。
  - **B6（`10107` 未闭合标签）**：补齐 `Skills[10107]` 备注第 5 行缺漏的 `>`，使 `<StartPushState2587: 100%>` 正常解析，开战同时挂上 `State 2587`（魔攻 ×1.05）与 `State 2588`（结算 ×1.05）；倍率 1.05 保持原版不动。
  - **B7（`CE 2500` 神农琉璃功与老档自愈）**：`Skill 10589` 改为 `occasion = 2`（菜单可用）；`CE 2500` 在 9→10 层扣 3000 积分后重算 `v[752] = floor(v[206]/30)`（需满 18000 积分才一次连升，不再少收 3000），10→11 层补独立入口并遗忘 `10589`（不再锁死、不再双叠成 +650%）。老档自愈（`XQilinxing.after_load`）：双持 `10589+10591` 读档自动遗忘 `10589` 并补 `10590`；锁死在 `10589` 读档即可在菜单点 `10589` 升 `10591`；同时清理旧档因空号共享残留的 `[7400,7403,7429..7432,7434,7435]`。
  - **B8（保留实效不动）**：`10098` 保持 `scope=2` 全体、`CE 9024/9025` 保持 100% 追击。理由：T698 cc 核将 B8 归为「拿不准是丢是错」，改回单体／50% 属于削弱原版表现，按「数值不动、不自行压数」口径保留实效。
  - **B9／B10／B11／B13**：`XLeadActor.skill_of(142)` 西游档返回 `10102`；`XActor.action_plus_set` 为 142 的 `10104 踏水无痕` 补回被覆盖的 `0.35` 再动；`CE 9039` 补第 1 段 142 在队判、上限改严格 `< 120/240/290`、三段改互斥避免一杀 +3；`CE 1438` 提示去掉 `$gameVariables.value(7989)` 误读改为 `'获得了 麒麟啸风甲！'`。

## 修前 vs 修后强度量数（报协调，未自行压数）

- **测试口径**：西游档 70 级 142 天海麒麟星（`W73 麒麟对剑` + `A49 般若` + `A135 冥地麒麟` + 神农 10 层 `10589` + `10590` + 除魔值 `v[1540]=120`）+ 队友 1 号狗逍遥，目标 `Troop 470` 暗悟空（256 亿血高防木桩，无暴击预览 `XDamage.preview_hit` × 动作序列实际段数；天剑后置项为人剑→地剑挂上三教极元 2733/2735 与人问 2734/地问 2736 后的单段 × 段数）。

| 指标 | 修前（`ENABLED=false`） | 修后（`ENABLED=true`） | 变化倍率 | 主要贡献项 |
| --- | ---: | ---: | ---: | --- |
| 142 自身最大法力 MMP | 66,902 | 87,715 | 1.31× | B3 W73 去扣半蓝 + B4 般若 ×1.2 |
| 142 自身魔攻 MAT | 2,704 | 3,605 | 1.33× | B4 般若 ×1.2 + B6 `10107` 2587 ×1.05 |
| 队友 1 号最大生命 MHP | 6,016 | 9,024 | 1.50× | B2 `10102` 共享 `State 2584` MHP×1.5 |
| 队友 1 号物防 DEF | 288 | 446 | 1.55× | B2 `10105` 共享 `State 2586` DEF×1.5 + `2584` ×1.05 |
| 人剑 `10098`（单段 × 段数） | 40.12M × 3 = 120.35M | 55.28M × 7 = 386.96M | 3.22× | B1 10108(+1段)+10592(+3段)、B3/B4/B6 面板 |
| 地剑 `10099`（单段 × 段数） | 41.40M × 3 = 124.21M | 56.96M × 7 = 398.71M | 3.21× | 同上 |
| 天剑 `10100`（人地剑后，单段 × 段数） | 60.23M × 5 = 301.16M | 323.37M × 7 = 2,263.58M | 7.52× | B3 W73 神圣 +150%、B1 10592(+2段)+三教极元+人/地问 ×1.5 |
| **三连一套估伤总计** | **545.73M** | **3,049.25M** | **5.59×** | 以上叠加（未调任何技能公式倍率，未自行压数） |

> 另注：B2 修好光环共享后，除 142 自身外，同队队友也吃到 `State 2584`（MHP×1.5、MMP×2.0、六维×1.05、爆伤+25%）、`State 2586`（双防×1.5、闪避+50%、全系减伤+5000）、进阶 `10616~10619` 与 `Armor 134` 御天光环 `4892/2291`，全队坦度与输出增益显著，报协调一并评估。

## 交接板

- 下一步：合并本分支后，若 Kyo 拍板 W74/W75 升级链材料与战甲配方 460/462 材料（或需对修后 5.59× 输出做强度锚定），再开后续单实施。
- 用户试玩说明：西游档 142 天海麒麟星三誓连招（三教极元／人问／地问／圣剑三绝）、光环共享、专武神圣增伤与去扣半蓝、法宝般若 ×120%、麒麟*天诛、神农琉璃功 9→11 层（老档锁死／双叠自动修复）、除魔值、自动战斗 AI 均已修复，天启篇不受影响。
- 需要用户决定（要 Kyo 定）：
  1. **B3 `W74 / W75` 专武升级链（新图纸、掉率与配方材料）**：原版 `W73/W74` 卡面写升级图纸在 40 未知暗悟空（`E584`）／50 未知心月嘤（`E601`）掉落，`CE 1298/1299`（道剑图纸）存在但 0 调用且串至已被占用的 `456/457`，原库无图纸物品与配方材料。**候选方案 A**：参照同款「道剑图纸」`千古啸*极/尘`（`E584`/`E601` 0.5% 掉 `Item 1055/1056`），仅西游档表外新增两张图纸由 `E584`/`E601` 各 0.5% 掉落，调 `CE 1298/1299` 学新配方 `463/464`（`W73 + 不朽结晶 236×50 → W74`；`W74 + 不朽灵魂 640×50 → W75`，参考 `R102～R197` 极／圣武器配方）。请 Kyo 拍板材料与掉率（或维持仅 `W73`）。
  2. **B5 战甲配方 `460 / 462` 材料清单**：`Item 3055/3056`（狗逍遥掉落）已调 `CE 9035/9036` 学 `crafting learn 460/462`（珠宝 1 级，产物 `Armor 134/135`），但原库配方表只到 458 缺材料表。**候选方案 A**：参照 `R457/R458` 风格，仅西游档在 `XCrafting` 补 `460`（`Armor 7989×1 + 人道意志碎片 2530×200 + 锻造锤 2867×5 → Armor 134`）与 `462`（同材料 `→ Armor 135`），类别「珠宝」。请 Kyo 拍板材料（或维持仅小爱莉赠送）。
  3. **修后强度评估**：接通原版断链后 70 级三连估伤由 `545.73M` 升至 `3,049.25M`（5.59×）且全队吃到强力光环，请 Kyo 确认是否维持原版接通态或另开单按狂刀标尺定锚。

## 进度账

- 西游档角色移植补漏：142 天海麒麟星 A 类（A1/A2/A3）与 B 类确证坏点全部完成修复与老档自愈，天启篇零影响；待 Kyo 拍板项（W74/75 图纸配方、460/462 材料、强度是否调数）已明确登记。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDB.rec` / `XDB._rec_xiyou` | 3462 处（`git grep -nE '[^[:alnum:]_]rec[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 3462 处逐处结论：仅在 `XQilinxing.xiyou_save_on()`（西游档且非天启篇且开关开）且命中 `touches()` 的 142 相关条目时返回缓存副本；无存档、天启篇、非 142 条目全部原样返回；`xiyou_t574_lag` 43,141 条快慢双路逐条核对 0 差异 |
| `XState.new_game` | 744 处（`git grep -nE '[^[:alnum:]_]new_game[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 744 处逐处结论：仅在西游档新开局写入 `flags._transplantGapBackfill = 1`（原版 `setupNewGame` 语义），天启篇与回退开关关时跳过，不影响任何既有流程 |
| `XState.new_game_blank` | 391 处（`git grep -nE '[^[:alnum:]_]new_game_blank[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 391 处逐处结论：同 `new_game`，仅西游档新局写入一次性补发版本标记，防止新局误触发老档补发 |
| `XState.from_dict` | 252 处（`git grep -nE '[^[:alnum:]_]from_dict[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 252 处逐处结论：末尾在 `XXiyouNerf.after_load` 后追加 `XQilinxing.after_load(s)`，天启篇只做只读守卫（或把意外带西游补丁的跨档装备还原原版），西游档幂等执行 A2 补发、CE 2500 老档自愈与既有 7 件装备双向同步 |
| `XActor.action_plus_set` | 50 处（`git grep -nE '[^[:alnum:]_]action_plus_set[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 50 处逐处结论：仅西游档 142 且已学 `10104` 时追加 `0.35`，其余角色与天启篇零变化 |
| `XActor._skills_switches` | 1 处（`git grep -nE '[^[:alnum:]_]_skills_switches[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 1 处逐处结论：仅增 1 位 `XQilinxing.ENABLED` 纳入缓存失效键，切换开关即刻失效不留脏缓存 |
| `XBattler._states_memo_xiyou_tag` | 2 处（`git grep -nE '[^[:alnum:]_]_states_memo_xiyou_tag[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 2 处逐处结论：增 bit 4 反映 `XQilinxing.xiyou_save_on()`，天启篇恒 0，`xiyou_t581_states_memo` 17/17 通过 |
| `XCanglong.original_data` | 44 处（`git grep -nE '[^[:alnum:]_]original_data[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 44 处逐处结论：同步关闭 `XQilinxing.ENABLED`、`GAP_BACKFILL` 与 `XSmartAI.FIX_IMPORTED_AI_BALANCE` 并清缓存，确保全部原版参照测试回到冻结源数据 |
| `XStarWarehouse.deposit_gear` / `withdraw_gear` | 41 处 / 27 处（`git grep -nE '[^[:alnum:]_](deposit_gear\|withdraw_gear)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 41 / 27 处逐处结论：同 `XXufeng`/`XXiyouNerf` 仅对 `W73/74/75`、`A49/133/134/135/7989` 双向同步并带事务回滚快照，其余装备零影响 |
| `XSmartAI._safe_damage` / `FIX_IMPORTED_AI_BALANCE` | 13 处（`git grep -nE '[^[:alnum:]_]_safe_damage[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 13 处逐处结论：仅西游档 141～166 伤害技由硬编码 `0.01` 改为 `XImportedBalance.outgoing_rate(a)`（与原版 v0.62.12 一致），天启篇 `tq_on()` 不走此分支，`xiyou_smart_ai` 5355/5355 全通过 |
| `XLeadActor.skill_of` | 12 处（`git grep -nE '[^[:alnum:]_]skill_of[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 12 处逐处结论：原 `Star_LeadActor` 表查不到时，仅西游档 142 返回 `10102`，其余角色与天启篇仍返回 0，`xiyou_party_skills` 214/214 全通过 |
| `XActorDamageHooks.module_parts` | 3 处（`git grep -nE '[^[:alnum:]_]module_parts[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 3 处逐处结论：挂于末段返回数组不改段数与 `MODULE_TAGS`/`REST_TAGS`，仅西游档 142 天剑打仅带人问 `2734` 目标时返回 `finalMultiplier ×1.5`，天启篇恒空，`xiyou_tianqi_phase4_modules` 85/85 通过 |

## 实测与云端选测

- 本地专项与回归（全加 `--audio-driver Dummy`，临时 HOME，Godot 全机 ≤4）：
  - `res://tests/xiyou_t702_qilinxing.tscn`：101/101 通过
  - `res://tests/xiyou_t574_lag.tscn`：44/44 通过（西游／无存档／天启三档 43,141 条快慢双路 0 差）
  - `res://tests/xiyou_t581_states_memo.tscn`：17/17 通过
  - `res://tests/xiyou_party_skills.tscn`：214/214 通过
  - `res://tests/xiyou_smart_ai.tscn`：5355/5355 通过
  - `res://tests/xiyou_tianqi_phase4_modules.tscn`：85/85 通过
  - `res://tests/xiyou_tianqi_t566.tscn`：20/20 通过
  - `res://tests/xiyou_tianqi_smart_ai.tscn`：95/95 通过
  - `res://tests/xiyou_tianqi_brand.tscn`：248/248 通过
- `--oracle` 与来源／空壳检查：
  - `03_再刷重制_Godot/03_转换工具/mv_oracle/guard_check.cjs`：16/16 通过
  - `03_再刷重制_Godot/03_转换工具/mv_oracle/boot_check.cjs`：`db: true, plugins: 165, modulesFailed: [], errors: [], version: v0.62.12`
  - `03_再刷重制_Godot/03_转换工具/验证西游来源.py`：`inputs: 3435, runtimeInputs: 411, outputs: 3601, issues: []`
  - `03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（99 个脚本，1006 个函数都有）
- 云端选测：
  - 第 1 轮（提交 `e4028bede`，run `https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47474498319`）：854/857 通过，暴露 3 处回归（`xiyou_tianqi_brand` 空补发写 flags、`xiyou_tianqi_t566` 未放行西游档 2733、`xiyou_tianqi_smart_ai` 仍按旧 ×0.01 断言），已于 `14e9c8ce1` 全部修复并本机复验通过。
  - 第 2 轮（提交 `14e9c8ce1`，run `https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47477384958`）：**857/857 全通过（16 片全部 success）**。

## 本分支提交

- `e4028bede` T702：西游档 142 天海麒麟星移植漏项与原版坏点修复、A1 AI 估伤与 A2 旧档补发（dev.待定）
- `14e9c8ce1` T702：修复云端选测 3 处回归（空补发不写 flags、t566 放行西游档 2733、smart_ai 适配 A1 修复）（dev.待定）
