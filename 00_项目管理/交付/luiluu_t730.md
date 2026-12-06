# 交付：luiluu/t730

- 车道／工作者：C 规则·战斗核心性能修复（前段排查与初稿 cc，接手修正验证与交付 ag）
- 状态：可合并

## 结论与改动要点

1. **问题定位**：西游档奈叶小魔炮（5703～5705 凰霞风暴、5706／5708／5709 厄临星爆）在付前 MP 算出 `_costmp` 接近 511 段（低于原版 ACS 512 段阈值）时最卡：全体 8 敌共 4080 下补段 `gainHp` 挤在同一次 `ACTION EFFECT` pull 里算完，本机 M1 Pro 卡死约 0.8 秒；随后伤害数字按一帧一个排队拖约 8 秒。天启篇技能重构已关闭 `postDamageCostRepeat`，不受影响。
2. **本单修复（仅西游档生效，天启篇零触碰，全部带独立开关可回退）**：
   - **A3 补段合批（`XNanoha.BATCH_EXTRA = true`）**：`XNanoha._batch_plan` 检查全套守卫（西游档、非预览、无错误、无未登记钩子、无原生护盾、无护盾账本、谷雨不包临时事件、非异化敌人、无异化生命池／嫁祸／逆祷阻断、无异化／Boss 输出放大），在保证打不死（`step×k < hp`）或已阵亡且生命为 0 时，将连续 `k` 下同值补段合并为一次 `ctx.gain(t, "hp", -dmg)`，并将结果槽 `hpDamage` 恢复为单段值 `value`、`record_hp` 按逐段顺序循环累加 `k` 次 `floorf(value)`（保证超 `2^53` 高属性时浮点加法舍入与逐段逐位一致）；致命那一下、带护盾／账本／包装介入时照旧逐段结算。针对西游档后期 Boss／木桩超 `2^53` 大血量（`1e16～1e20`），验证同一二进制指数区间内浮点单步舍入步长不变，按精确单步步长 `step * k`（单步被精度吞噬时传单次 `-value`）合批，保证与逐段按位完全一致。
   - **A1 补段不拍快照兜底（`XNanoha.LIGHT_EXTRA = true`、`XResourceContext.light`）**：西游档奈叶补段期间（含超 512 段原版 ACS 尾段 `gain`）跳过 `XResourceContext._gain` 的 `before／after` 深拷贝快照，尾段完成后恢复 `was_light`，不影响 `requestedDelta`／`actualDelta`（璇「余辉」、智能 AI 估盾均不读快照）与后续 `establish` 快照。
   - **B1 补段弹字限量（Kyo D319，`XNanoha.POPUP_CAP = true`）**：通过 `XNanoha.popup_extra_cap`／`append_extra_popup` 让奈叶补段与后置附加 HP 伤害（`state_effects.gd` 轮回困难 1460/1461 `user_param_damage`、智识护符 1450、`hit_extra_pct`）共用同一显示上限，西游档每个目标连首段最多显示 96 个 HP 伤害数字（首段 1＋`r.extra` 最多 95，对齐原版超 512 段 ACS 上限），超出部分照常扣血与计入伤害统计、不再追加弹字。
3. **接手修正与 R1 返修记录**：
   - 初次接手修正 4 处问题（见 `366c84bd2`、`9e7d5c89f`）：精准检查异化状态取代 `has_meta("xalien")`、修正合批后 `hpDamage` 符号、补齐 A1/B1 仅西游档守卫、支持超 `2^53` 大血量精确合批。
   - **R1 返修（回应小o 核退回 P2×2、P3×1，见 `b32b3da84`）**：
     - **P2-1（`nanoha.gd:170`）**：合批 `k >= 2` 分支的 `r.record_hp` 由 `floorf(value) * k` 改为循环累加 `k` 次 `floorf(value)`，消除高属性 511 段超过 `2^53` 时的浮点加法舍入差；新增 `high_stat.511`（`mmp/mat/luk` 满上限，确认 `mul != off` 触发舍入差且 `batch`/`all` 与 `off` 逐位相等）。
     - **P2-2（`nanoha.gd:159`、`state_effects.gd:485`）**：新增 `XNanoha.popup_extra_cap`／`append_extra_popup`，`post_damage` 与 `state_effects.gd` 中 `user_param_damage`（轮回 1460/1461）、`hit_extra_pct`、`_erudition_establish_1450`（智识 1450）共用西游档每目标 `r.extra` 最多 95 个（连首段 96 个）总显示额度，超出照常扣血与统计；新增 `reinc.511`／`reinc.95`／`reinc.600`／`reinc.50`／`erudition.511` 与边界校验。
     - **P3-1（`nanoha.gd:179`）**：将 `ctx.light = was_light` 移到原版 ACS 尾段 `gain` 之后，尾段同样免拍全快照并在退出后正确恢复；新增 `acs_tail_light.plain`／`acs_tail_light.reinc` 校验。

## 修复前后性能与弹字时长对比（本机 M1 Pro，敌群 357 8 敌，无头）

探针：`03_再刷重制_Godot/01_Godot工程/tests/t730_nanoha_lag.gd`（`--headless --audio-driver Dummy`，临时 HOME，奈叶 99 级、开关 2494）。

### 一、逻辑层：一次 `act` 耗时（ms）

| 技能 | 每目标段数 | 改前耗时（ms） | 改后耗时（ms） | 变化 | 改后关补段对照（ms） |
| --- | --- | --- | --- | --- | --- |
| 5705 全体×8 | 64 | 133.2 | **41.3** | −69.0% | 41.0 |
| 5705 全体×8 | 128 | 225.3 | **42.2** | −81.3% | 43.0 |
| 5705 全体×8 | 256 | 403.4 | **41.8** | −89.6% | 41.1 |
| **5705 全体×8** | **511（最坏点）** | **767.0**（复跑 733） | **44.0** | **−94.3%** | 41.3 |
| 5705 全体×8 | 512 | 818.8 | **38.8** | −95.3% | 39.6 |
| 5705 全体×8 | 2000（ACS） | 202.0 | **50.1** | −75.2% | 47.4 |
| 5709 单体 | 64 | 24.9 | **11.5** | −53.8% | 12.2 |
| **5709 单体** | **511** | **110.4**（复跑 96） | **11.0** | **−90.0%** | 11.1 |
| 5709 单体 | 2000（ACS） | 28.8 | **14.4** | −50.0% | 14.2 |

### 二、画面层：真实路径（`XBattleStream`＋`_play`＋弹字排队，西游 5705×8 敌，无头）

| 指标（5705×8 敌 511 段） | 改前（逐段＋全弹） | 改后（A3＋A1＋B1） | 变化 | 改后 2000 段对照 |
| --- | --- | --- | --- | --- |
| 逐段 pull 最长（`stream_max_pull_ms`） | 795～807 ms | **79.5 ms** | **−90.1%** | 77.3 ms |
| 最长一帧间隔（`frame_gap_max_ms`） | 812～826 ms | **100.3 ms** | **−87.8%** | 97.9 ms |
| **补段后弹字排队帧数／时长（`drain`）** | **477 帧 ／ 7948 ms（≈7.95 s）** | **62 帧 ／ 1033 ms（≈1.03 s）** | **−87.0%** | 62 帧 ／ 1035 ms |
| 整次演出总帧数／墙钟（`play` 含排队） | 584 帧（≈9.7 s） | **169 帧 ／ 2806 ms（≈2.81 s）** | **−71.1%** | 169 帧 ／ 2799 ms |
| 补段弹字总数（8 敌合计） | 4080（每敌 510 补＋1 首＝511） | **760（每敌 95 补＋1 首＝96）** | −81.4% | 760 |
| 排队期间帧间隔 p50／p95／峰值弹字 | 16.5／21.4 ms（有窗），364 个 | 15.2／20.8 ms，364 个 | 持平 | 15.0／21.6 ms，364 个 |

- 64 段对照（未触及 96 上限）：弹字排队保持 29 帧／484 ms 不变；`stream_max_pull_ms` 由 135～151 ms 降至 **51.0 ms**，最长一帧由 150～166 ms 降至 **65.8 ms**。
- 511 段与 2000 段现在耗时和弹字时长完全持平（总演出约 2.8 s、弹字排队约 1.03 s），消除了 511 段卡顿断崖。

## 变更记录草稿

## 2026-12-06 【ag·未经审查】T730：修复西游档奈叶多段技能卡顿（补段合批、免快照与弹字限量 96）（dev.待定）

- 西游档奈叶小魔炮大招（5703～5709）新增三项独立可回退开关（仅西游档生效，天启篇零触碰，O 号待总装按需补）：
  - `XNanoha.BATCH_EXTRA`（A3 补段合批）：无护盾、护盾账本、谷雨临时事件、异化／Boss 输出包装介入时，将同一目标打不死段与阵亡后残段合并为一次 `gain`（超 `2^53` 大血量按精确浮点单步步长合并，按位与逐段一致；`record_hp` 按逐段顺序累加保证高值浮点舍入逐位一致），致命段与有包装段照旧逐段走。
  - `XNanoha.LIGHT_EXTRA`＋`XResourceContext.light`（A1 兜底）：补段期间（含原版 ACS 尾段 `gain`）跳过结算日志 `before／after` 深拷贝快照，尾段后恢复。
  - `XNanoha.POPUP_CAP`（B1，Kyo D319）：西游档每个目标连首段最多显示 96 个 HP 伤害数字（首段 1＋`r.extra` 最多 95，与轮回难度 1460/1461、智识 1450 等后置附加伤害共用总显示额度），超出部分照常结算与记账不弹字。
- 玩家可见：修复奈叶多段大招高蓝量时卡顿及伤害数字拖曳过长的问题，每个目标最多显示 96 个伤害数字，实际伤害与击杀判定不变。
- 实测前后对比（M1 Pro 无头，5705 打 8 敌 511 段）：逻辑层 `act` 耗时 767.0 ms → 44.0 ms（−94.3%）；画面层单帧峰值 812～826 ms → 100.3 ms（−87.8%）、`stream_max_pull_ms` 795～807 ms → 79.5 ms（−90.1%）；弹字排队 477 帧／7.95 s → 62 帧／1.03 s（−87.0%），整次演出 584 帧 → 169 帧／2.81 s（−71.1%）。
- 新增对照专项 `tests/xiyou_nanoha_batch.tscn`（96/96 通过，同种子逐段 vs 合批、常规与超 `2^53` 血量、`1e20` 木桩、高属性 511 段 `record_hp` 浮点舍入逐位一致、击杀、护盾／账本、异化镜骸、超 512 段 ACS 及尾段免快照、轮回困难 1460/1461 与智识 1450 附伤 96 总显示额度、单体 5709、多回合、共享击杀、合并次数、三开关独立回退、天启篇无影响）与性能探针 `tests/t730_nanoha_lag.tscn`。
- 验证：本机 `xiyou_nanoha_batch` 96/96、`xiyou_nanoha` 311/311、`xiyou_troop_events` 7381/7381、`xiyou_determinism` 372/372、`工具回归.py` 24/24、`语法检查.py` 0 问题、`发行空壳.py check` 通过；云端选测 109 个场景（9 片）全过（https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47644149890 ）。
- 提交：见本分支提交清单（含前段排查 `ca0bd299d`、初版修复 `366c84bd2`、R1 返修 `b32b3da84` 与交付单收尾提交）。

## 交接板

- 下一步：总装安排 R1 复核并合并 `luiluu/t730`（重点复核 `nanoha.gd`、`state_effects.gd`、`resource_context.gd`、`guyu.gd`）。
- 用户试玩说明：西游档奈叶高蓝量施放小魔炮大招（5703～5709）不再卡帧，弹字队列由约 8 秒缩至约 1 秒（每目标最多 96 个数字），伤害与击杀结果不变。
- 需要用户决定：无（D319 已拍板 B1 限量 96）。

## 进度账

- 无（西游档战斗核心性能缺陷修复，不改阶段完成度）

## 可优化（流程／工具／效率）

- 建议：8 个目标的全体技能本身每个目标约 5～7 ms（天启篇两段×8 一次 pull 68 ms、西游 1 段×8 61 ms），开招／每段那一帧 60～130 ms，任何角色的全体技能都有，主要来自每次扣血的 `refresh`＋快照；可归后续战斗核心优化车道处理。
- 建议：结算日志 `before／after` 快照仅给专项与诊断读取，战斗实机无读取者，可评估做成「仅测试／诊断时拍快照」开关，所有扣血可省约 16%。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XNanoha.post_damage` | 调用方 1 处逐处结论（`git grep -nE '[^[:alnum:]_]post_damage[[:space:]]*\(' -- '*.gd'`） | `modes/xiyou/battle/battle_logic.gd:3623`：唯一调用处；仅在西游档对满足全套守卫的同值补段合批，`record_hp` 按逐段顺序累加保高值浮点舍入逐位一致，`ctx.light` 延后至 ACS 尾段结束后还原，`r.extra` 与后置附伤共用 95 上限；`xiyou_nanoha_batch` 96/96 与 `xiyou_nanoha` 311/311 锁住数值、击杀与轨迹逐项一致。 |
| `XStateEffects.run_one`／`_erudition_establish_1450` | 游戏代码调用方 5 处逐处结论（`git grep -nE '[^[:alnum:]_]run_one[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'` 计 5 处调用；`_erudition_establish_1450` 仅 `state_effects.gd:420` 1 处；全仓含测试共 124 行） | `battler.gd:872,875`、`nanoha.gd:286`、`state_effects.gd:342`（`run` 入口）、`tianqi_ledger.gd:396`：仅改 `user_param_damage`（485 行）、`hit_extra_pct`（494 行）与 `_erudition_establish_1450`（956 行）的 `r.extra` 追加走 `XNanoha.append_extra_popup`／`popup_extra_cap`；仅西游档且 `POPUP_CAP=true` 并在已达 95 上限时止增弹字，扣血、`record_hp`、`combo_hp`、天启篇及无存档单元测均零变化，`xiyou_troop_events` 7381/7381 与云端 109 场景全过。 |
| `XResourceContext._gain` | 调用方 3 处逐处结论（`git grep -nE '[^[:alnum:]_]_gain[[:space:]]*\(' -- '*.gd'` 粗数 28 处，其中 25 处为 `formula_execution.gd`/`formula_program.gd`/`state_effects.gd` 及测试辅助脚本里的同名函数；`XResourceContext._gain` 实际调用仅 3 处） | ① `resource_context.gd:132`（`gain` 非 HP/预览早返）、② `resource_context.gd:143`（`gain` HP 主路径）、③ `tests/t730_nanoha_lag.gd:250`（微基准探针）：`light` 默认 `false`，仅在西游档 `XNanoha.post_damage` 期间（含原版 ACS 尾段）置为 `LIGHT_EXTRA` 并在尾段结束后立即恢复 `was_light`；置真时仅跳过 `before／after` 快照（改空字典），不改扣血、结果槽、`actualDelta`/`requestedDelta` 与刷新逻辑，3 处均不受破坏。 |
| `XGuyu.isolated_begin`（及新增 `XGuyu.would_isolate`） | 调用方 1 处逐处结论（`git grep -nE '[^[:alnum:]_]isolated_begin[[:space:]]*\(' -- '*.gd'`） | `resource_context.gd:138`：`isolated_begin` 函数体未改，仅在其后新增只读查询 `would_isolate()`（仅由 `nanoha.gd:214` 调用）判断谷雨在场时是否会包临时事件，原调用处行为零变化。 |
| 新增开关与辅助函数 `XNanoha.BATCH_EXTRA`／`LIGHT_EXTRA`／`POPUP_CAP`（默认全 `true`）、`XNanoha.popup_extra_cap`／`append_extra_popup`、`XResourceContext.light`（默认 `false`） | 仅 `nanoha.gd`、`state_effects.gd`、`resource_context.gd` 与 `tests/xiyou_nanoha_batch.gd` 引用 | 三开关均严格限定西游档生效且独立可回退为 `false`（回到逐段、拍快照、全弹）。 |

## 待交叉核查（核心文件清单）

本次改动涉及核心战斗结算文件，请重点交叉核查：
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/nanoha.gd`（`post_damage`、`_batch_plan`、`popup_extra_cap`／`append_extra_popup`、三开关）
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/state_effects.gd`（`user_param_damage`、`hit_extra_pct`、`_erudition_establish_1450` 共用 96 弹字额度）
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/resource_context.gd`（`light` 字段、`_gain` 快照开关）
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/guyu.gd`（新增只读守卫 `would_isolate`）

## 验证

- **对照专项**：`xiyou_nanoha_batch.tscn` **96 / 96 通过**（常规血量、超 `2^53` 血量、`1e20` 木桩、高属性 511 段 `record_hp` 浮点舍入自证与逐位一致、半路／精确／首段击杀、原生护盾、护盾账本、异化镜骸、超 512 段 ACS 及尾段免快照、轮回困难 1460/1461 与智识 1450 附伤共用 96 总显示额度及 95/96 边界、单体 5709、多回合轨迹、队友共享击杀、合批次数验证、三开关独立回退、天启篇不受影响）。
- **原有专项**：`xiyou_nanoha.tscn` **311 / 311 通过**（含 `nanoha3_oracle` 41 例）；`xiyou_troop_events.tscn` **7381 / 7381 通过**（含 1460/1461 轮回附伤专项）；`xiyou_determinism.tscn` **372 / 372 通过**。
- **性能探针**：`t730_nanoha_lag.tscn` 无头逻辑＋画面实测完成，前后对比见上表。
- **工具与门禁**：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` 0 问题（1364 个 `.gd`）；`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` **24 / 24 通过**；`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` 退出码 0（102 个脚本，1071 个函数齐备）。
- **云端选测**：提交 `b32b3da843`（`ci/luiluu/t730`，基准 `046b01674fd9004a320ad428a4ece3b6136c80e5`）**109 个场景、9 片全部通过**，最长一片 17.3 分钟，运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47644149890 （此前 `046b01674f` 61 个场景亦已全过：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47639612462 ）。
- **交付自检**：`python3 03_再刷重制_Godot/07_开发环境/交付自检.py` 退出码 0（快车道）。

## 本分支提交

- `ca0bd299d` T730 排查：奈叶补段卡顿（只查不改），探针与交付单
- `366c84bd2` T730：西游档奈叶补段合批（A3）、不拍快照（A1）、弹字限量96（B1/D319）及对照专项
- `046b01674` Merge branch 'main' into luiluu/t730
- `9e7d5c89f` T730：完善交付单并清理探针恒真条件
- `b32b3da84` T730 返修 R1：逐段累加 record_hp、后置附伤共占 96 弹字额度、ACS 尾段免快照
- （本交付提交）T730 返修 R1 交付单更新
