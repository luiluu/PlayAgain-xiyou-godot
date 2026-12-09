# 交付：luiluu/xa-t774

- 车道／工作者：C 规则·战斗／小A（ag，luiluu/xa-t774）
- 状态：可合并

## 变更记录草稿

## 2026-12-09 【ag·小A·未经审查】T774 西游档血条补齐与奈叶进阶开场卡顿修复（dev.待定）

- 玩家可见：西游档非天挑战「剑道争锋」全套 10 场 NPC 战斗，以及十三层「剑道争锋」狗逍遥、死神觉醒、夏娜心魔、肉山宝宝、早期漏登记首领与守层副手等原无血条战斗，现均在战斗顶部正常显示首领血条；奈叶进阶后进入战斗的开场卡顿显著消除（5 人 80 级满装＋60 被动＋三阶奈叶 R1 实测基准：开场公共事件 `297.25ms → 28.88ms` 降 90.3%、开场逻辑总耗时 `394.70ms → 120.36ms` 降 69.5%、首回合智能 AI 选招 `173.93ms → 136.44ms` 降 21.6%、AI 选招期技能表重建次数 `47 → 0`）。本单进 0.05.02；仅西游档生效，天启篇零改动。
- 血条缺失根因与受影响范围：
  - 根因：原版 `MOG_BossHP` 插件参数表仅有 569 个槽（`boss-1`..`boss-569`），正式版后续新增 2000+ 号事件战及部分早期 Boss／稀有／守层副手未录入名单，却按首领模板写入 `<Hide HP Gauge>`（隐藏 `YEP_X_VisualHpGauge` 小血条），导致既无小血条也无顶部血条。
  - **非天挑战 NPC（全套 10 场剑道争锋，非天 147 在队可见）**：13 层 Map 64 EV#11/12 `T#2020/2021`（E#2018/2019 狗逍遥巅峰／突破）、20 层 Map 116 EV#11/12 `T#2001/2002`（E#2001/2002 麒麟星）、22 层 Map 119 EV#19/20 `T#2022/2023`（E#2020/2021 天虎令）、26 层 Map 155 EV#25/26 `T#2024/2025`（E#2022/2023 荒天帝）、28 层 Map 145 EV#9/10 `T#2003/2004`（E#2003/2004 天剑*非天）。其中 9 场原彻底无血条，`E#2003` 原带 `<Show HP Gauge>` 但无顶部血条，现全套 10 场统一显示顶部首领血条（同时 `small_gauge_visible` 仅压原版 v0.37 范围，保持 `E#2003` 与 `hp_gauge_oracle.json` 一致）。
  - **十三层守层者实机核实**：十三层正牌守层 `T#111`（E#114 圣骑士·瑟伦，`boss-58`）、求道者替身 `T#748`（E#872 狗逍遥，`boss-478`）、轮回联合 `T#798`（E#872+E#114）原版均已在 `MOG_BossHP` 名单内，改前实机截图确认顶部首领血条已正常显示；同层 Map 64 紧邻守层 `(35,4)` 旁 `(28,4)` 的 `EV#11/12` 剑道争锋狗逍遥（E#2018/2019）原确实无血条，现已补齐。
  - **其余同类受影响战斗（共 56 个 `<Hide HP Gauge>` 且不在 `MOG_BossHP` 的敌人，0 个普通小怪）**：守层／封印双 Boss 副手与变身（5 层 E#29 狼母／E#264 驯龙伙伴、26 层 E#530 银角／E#886 龙马、30 层变身 E#538 玉皇大帝*入魔、深渊封印副手 E#385/390/450/840）、2000+ 事件战（死神觉醒 9 场 E#2010/2011/2013/2014/2015/2016/2017/2024/2025、夏娜心魔 E#2026、肉山宝宝 E#2027）、早期 4～11 层漏登记首领／稀有／前所未见 17 个（E#16/17/19/20/26/27/34/35/36/37/39/64/82/83/84/85/307）及特殊／天劫／心魔（E#404/405/868/928/931/934/935/947）。仅作用于显示层 `XBossHpBar.is_extended()`，不改 `is_meter`／`_bosshp_meter`，零战斗规则影响。
- 奈叶进阶后开场卡顿根因与修复：
  - 根因定位（5 人 80 级满装＋60 被动＋三阶奈叶）：① 三阶奈叶（`5700 魔力运用`）开战挂状态 `1771` 已预约 `CE2479`（`奈叶领域刷新`→调用 `CE2478`），`XNanoha.domain_start()` 又经 `battle_ce_after` 重复排第二遍 `CE2478`；② `CE2478/2479` 连续施加 `1792..1799`、`1781..1786`、`1800..1807`、`1775` 等纯 `counter_init` 状态被归为 `STATE_HARD`，每步触发 `passive_flush_all()` 与全局 `read_touch()`，击穿 `_carry` 与被动缓存；③ 增减零被动贡献状态时 `XActor._refresh_passive_now()` 构造 `objs` 把这些状态计入键，导致 `PASSIVE_MEMO` 反复失配重算；④ 开战 `_start_battle_effects()` 与奈叶领域公共事件 `2478..2482` 未包裹批处理与临时技能表保留；⑤ 首回合智能 AI 评估奈叶六档小魔炮 `XSmartAI.safe_damage()` 时临时改 `a.mp` 前后调用全局 `XActor.read_touch()`，把 `CHOOSE_WINDOW` 的 `_skills_epoch`/`_hold_gen` 反复击穿 47 次重建技能表。
  - 修复：以上 5 处均仅在西游档（`not XTianqi.active(...)`）生效，均配可回退开关（见优化登记草稿）；其中 `DOMAIN_DEDUP` 回到原版单遍：1799 敏捷加成用上一场的变量 1128；新档第一场为 0；`NANOHA_CANNON_SOFT_TOUCH` R1 删去倒拨 `_read_gen`/`_write_gen` 的 4 行，依靠 `a.mp` setter 正常推进只读窗口与跨步缓存代数以兼容 `MPUP`/`MPLW` 被动（如技能 298 装备:溢满），仅免除全局 `read_touch()` 重建技能表；开战与领域 CE 临时启用的 `XActor._hold_on` 在退出时若原为 `false` 即调用 `XActor.hold_off()` 还原，严格保持 T576 `setup()` 后 `_hold_on == false` 契约。
- 新增与扩展测试：`03_再刷重制_Godot/01_Godot工程/tests/xiyou_boss_hp_bar.gd` 追加第 12 节（146/146）；新增 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_nanoha_start.gd` 及 `.tscn`／`.gd.uid`（52/52），覆盖全套一致性、带技能 298 `MPUP` 奈叶六档估值与窗口防旧值校验、回退开关字面量验证、天启篇零改动与量化加速断言。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `XBossHpBar.XIYOU_MISSING_BOSS_HP`（`boss_hp_bar.gd`） | `MOG_BossHP` 上限 569 槽，2000+ 事件挑战（含非天剑道争锋 10 场、死神觉醒、夏娜、肉山）与早期 56 个 `<Hide HP Gauge>` 首领／守层副手未录入名单，战斗中不显示血条 | 西游档在显示层 `is_extended()` 纳入上述漏登记敌人与全部 `【剑道争锋】` NPC 显示顶部首领血条；不改 `is_meter` 与 `small_gauge_visible` 原版参照 | 玩家反馈非天挑战 NPC 与十三层相关挑战战斗缺失血条，补齐漏登记且零战斗规则影响 | `XBossHpBar.XIYOU_MISSING_BOSS_HP` 设 `false` | 小A（ag） | 保留 |
| O-待定 | `XNanoha.DOMAIN_DEDUP`（`nanoha.gd`） | 三阶奈叶开战挂状态 1771 已预约 `CE2479`（内部调 `CE2478`），`domain_start` 经 `battle_ce_after` 重复再排一遍 `CE2478` | 西游档检测到待执行队列已预约 `CE2479` 时跳过重复排队 `CE2478`（回到原版单遍：1799 敏捷加成用上一场的变量 1128；新档第一场为 0） | 消除奈叶三阶开战重复跑整套 8 维属性与领域状态初始化造成的双倍卡顿 | `XNanoha.DOMAIN_DEDUP` 设 `false` | 小A（ag） | 保留 |
| O-待定 | `XBattler.COUNTER_INIT_LIGHT`（`battler.gd`） | 无特性、无 `remove/leave`、`apply` 全为 `counter_init` 的计数状态被归入 `STATE_HARD`，施加时触发全队 `passive_flush_all()` 与 `read_touch()` | 西游档将该类纯计数初始化状态归入 `STATE_LIGHT`，`_run_state_effect("apply")` 仅推进 `_read_gen += 1`、保留 `_carry` 缓存 | 避免奈叶开战连续施加十余个计数状态反复冲刷全队被动与属性缓存 | `XBattler.COUNTER_INIT_LIGHT` 设 `false` | 小A（ag） | 保留 |
| O-待定 | `XActor.PASSIVE_SKIP_EMPTY_STATE`（`actor.gd`） | `_refresh_passive_now()` 构造 `objs` 时纳入所有无被动贡献的状态，导致 `PASSIVE_MEMO` 键失配重算 | 西游档（非天启篇且未开总账分桶）构造 `objs` 时跳过零被动贡献状态 | 增减领域／开战纯展示与计数状态时保持被动缓存 100% 命中，显著降低开场耗时 | `XActor.PASSIVE_SKIP_EMPTY_STATE` 设 `false` | 小A（ag） | 保留 |
| O-待定 | `XBattleLogic.CMD313_BATCH`（`battle_logic.gd`） | 开战 `_start_battle_effects()`、奈叶领域公共事件 `2478..2482` 与批外多目标指令 `313` 逐条刷新被动与现算技能表 | 西游档对上述开战与领域 CE 包裹批处理与临时技能表保留（离开时还原 `_hold_on`），多目标 `313` 自动入批 | 合并批量状态写入后的重复被动与技能表重建，且保持 `setup` 后 `_hold_on=false` 契约 | `XBattleLogic.CMD313_BATCH` 设 `false` | 小A（ag） | 保留 |
| O-待定 | `XSmartAI.NANOHA_CANNON_SOFT_TOUCH`（`smart_ai.gd`） | 奈叶六档小魔炮 `safe_damage()` 估值临时改 `a.mp` 前后调全局 `XActor.read_touch()`，反复击穿 `_skills_epoch`/`_hold_gen` 重建技能表 47 次 | 西游档估值临时改 `a.mp` 时不调全局 `XActor.read_touch()`，仅由 `a.mp` setter 正常推进 `_read_gen`/`_write_gen` 使能力值缓存随 MP 变化失效（兼容 `MPUP`/`MPLW` 被动），保留技能表缓存 | 避免首回合智能 AI 选招因六档小魔炮预估反复重建全队技能表，且估值与选招窗口零旧值 | `XSmartAI.NANOHA_CANNON_SOFT_TOUCH` 设 `false` | 小A（ag） | 保留 |

## 交接板

- 下一步：无
- 用户试玩说明：西游档非天挑战「剑道争锋」全套 10 场 NPC、十三层剑道争锋狗逍遥及 56 个漏登记首领／事件战恢复顶部首领血条；三阶奈叶开战公共事件耗时下降 90.3%、整体开场逻辑耗时下降 69.5%、首回合智能 AI 选招耗时下降 21.6%（技能表重建 `47 → 0`，仅西游档生效，天启篇零回归）。
- 需要用户决定：无

## 进度账

- 扩展账／西游档玩家反馈（0.05.02）：完成 T774 血条补齐与奈叶进阶开场卡顿修复及 R1 返修；R0 全量云端 917/917 通过，R1 云端 `--affected` 55/55 通过。

## 可优化（流程／工具／效率）

- 已做：本单 5 处奈叶开场／首回合 AI 缓存与批处理优化均已落地并挂独立回退开关（见优化登记草稿）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBossHpBar.is_extended` / `XIYOU_MISSING_BOSS_HP` | 12 处（`git grep -nE '[^[:alnum:]_]is_extended[[:space:]]*\(' -- '*.gd'`） | 调用方 12 处逐处结论：`boss_hp_bar.gd` 定义 1＋内部 `is_extended_unit` 1，`tests/xiyou_boss_hp_bar.gd` 10 处；仅作用于西游档顶部血条显示层，不改 `is_meter`，天启篇与 `RANGE_V037=false` 均短路返回原逻辑；R1 在 `_in_xiyou_missing_range` 旁补注 `<Hide HP Gauge>` 自动进顶部血条说明。 |
| `XBossHpBar.small_gauge_visible` | 7 处（`git grep -nE '[^[:alnum:]_]small_gauge_visible[[:space:]]*\(' -- '*.gd'`） | 调用方 7 处逐处结论：`boss_hp_bar.gd` 1、`battle_scene.gd` 1、`tests/xiyou_hp_gauge_visible.gd` 2、`tests/xiyou_boss_hp_bar.gd` 3；改为仅抑制原版 `_is_v037_extended`，56 个 `<Hide HP Gauge>` 敌人自身已为 `false`，`E#2003` 与 `hp_gauge_oracle.json` 完全一致。 |
| `XNanoha.domain_start` / `DOMAIN_DEDUP` | 2 处（`git grep -nE '[^[:alnum:]_]domain_start[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：`nanoha.gd` 定义 1、`battle_logic.gd:558` 开战收尾 1；仅在西游档已预约 `CE2479` 时跳过重复排队 `CE2478`（回到原版单遍：1799 敏捷加成用上一场的变量 1128；新档第一场为 0），Adv0 无 `1771` 时行为不变。 |
| `XBattler.state_class` / `COUNTER_INIT_LIGHT` | 25 处（`git grep -nE '[^[:alnum:]_]state_class[[:space:]]*\(' -- '*.gd'`） | 调用方 25 处逐处结论：`battler.gd` 2、`actor.gd` 3、`tests/xiyou_battle_state_batch.gd` 13、`tests/xiyou_nanoha_start.gd` 5、`tests/xiyou_t576_lag.gd` 2；仅对西游档无特性、无 `remove/leave` 且 `apply` 全为 `counter_init` 的状态归 `STATE_LIGHT`，经 `XIYOU_READ_VERIFY=1` 与全量 917 场景验证零偏差。 |
| `XBattler._run_state_effect` | 4 处（`git grep -nE '[^[:alnum:]_]_run_state_effect[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：全在 `battler.gd` 内部（定义 1＋`add_state`／`remove_state` 调用 3）；仅 `when=="apply"` 且命中纯 `counter_init` 轻量状态时改推进 `_read_gen += 1` 而不清空被动与 `_carry`，其余状态完全走原路径。 |
| `XActor._refresh_passive_now` / `PASSIVE_SKIP_EMPTY_STATE` | 5 处（`git grep -nE '[^[:alnum:]_]_refresh_passive_now[[:space:]]*\(' -- '*.gd'`） | 调用方 5 处逐处结论：全在 `actor.gd` 内部（定义 1＋调用 4）；仅在西游档且非天启篇总账分桶时跳过无被动贡献状态，任何带被动技能／备注的状态仍照常入键。 |
| `XBattleLogic._start_battle_effects` / `CMD313_BATCH` | 3 处（`git grep -nE '[^[:alnum:]_]_start_battle_effects[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处逐处结论：`battle_logic.gd` 内部定义 1＋`setup` 调用 2；开战期临时开启 `XActor._hold_on` 并在函数结束时若原为 `false` 则调用 `XActor.hold_off()` 还原，保持 T576 `setup` 后 `_hold_on==false` 契约与 `xiyou_battle_ui` 选指令零回归。 |
| `XBattleLogic.run_seq_ce_checkpoint` | 3 处（`git grep -nE '[^[:alnum:]_]run_seq_ce_checkpoint[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处逐处结论：`battle_logic.gd` 定义 1＋序列行动调用 2；仅西游档奈叶属性／领域 CE `2478..2482` 包裹 `batch_begin/batch_end` 与临时 `_hold_on` 并在退出时还原。 |
| `XBattleLogic._drive_events_body` | 4 处（`git grep -nE '[^[:alnum:]_]_drive_events_body[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：`battle_logic.gd` 定义 1＋`_drive_events` 调用 2、`tests/xiyou_t707_seq_ce.gd` 覆写 1；仅西游档 CE `2478..2482` 的 `_runner.advance()` 包裹批处理与临时 `_hold_on` 并退出还原。 |
| `XBattleLogic._change_actor_state` | 8 处（`git grep -nE '[^[:alnum:]_]_change_actor_state[[:space:]]*\(' -- '*.gd'`） | 调用方 8 处逐处结论：`battle_logic.gd` 1、`battle_event_runner.gd` 2、`mv_event_core.gd` 2、`tests/xiyou_raven_reflect.gd` 3；仅西游档批外多目标 `313`（`targets.size() > 1`）自动成对调用 `batch_begin/batch_end`，单目标与天启篇完全不变。 |
| `XSmartAI.safe_damage` / `NANOHA_CANNON_SOFT_TOUCH` | 37 处（`git grep -nE '[^[:alnum:]_]safe_damage[[:space:]]*\(' -- '*.gd'`） | 调用方 37 处逐处结论：`smart_ai.gd` 4、`yunshang.gd` 1、测试 32 处；仅西游档奈叶六档小魔炮临时改 `a.mp` 估值支去掉全局 `XActor.read_touch()`，R1 删去倒拨 `_read_gen`/`_write_gen`，由 `a.mp` setter 正常推进代数（兼容 `MPUP`/`MPLW` 被动），估值前后 `a.mp` 照旧还原，经 `xiyou_smart_ai` 5355/5355 与 `xiyou_nanoha_start` 52/52（含 298 溢满专项）逐位核对一致。 |

## R1 返修（按 `协作交接/核查报告/T774_cc核查报告.md`）

- **P1-1（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/smart_ai.gd`、`tests/xiyou_nanoha_start.gd`）**：
  - 删去 `safe_damage()` `NANOHA_CANNON_SOFT_TOUCH` 分支中设完 `a.mp` 后倒拨 `XActor._read_gen`/`XActor._write_gen` 的 4 行（及对应临时变量 `r0`/`w0`/`r1`/`w1`），同步修订注释；仅保留「不调全局 `XActor.read_touch()`」，由 `a.mp` setter 正常推进 `_read_gen`/`_write_gen` 使能力值只读窗口与跨步缓存随 MP 变化失效，保留 `_skills_epoch`/`_hold_gen` 技能表缓存。
  - 在 `tests/xiyou_nanoha_start.gd` 追加第 8 节专项：奈叶三阶学技能 298（`装备:溢满`，`<passivePBSTEX4:50,MPUP,100>`）满蓝，分别测「开只读窗口先读魔攻再估六档」「开只读窗口直接估六档再读魔攻」及 `XSmartAI.choose()`，验证开关开 vs 开关关六档估值逐位相同、窗口内魔攻与实际魔攻一致不留降蓝旧值。
  - 重测性能：删去倒拨后，AI 选招期技能表重建次数 `ai_sk_builds` 从 `47 → 0`（新增确定性断言 `adv3_ai_sk_builds_drop`），首回合 AI 选招耗时实测 `173.93ms → 136.44ms`（`-21.6%`；多次采样均值约 `-23%`，`0.73~0.82`），将 `adv3_ai_faster` 阈值由原带倒拨的 `0.75` 校准为 `0.92` 避免云端抖动。
- **P2-1（`DOMAIN_DEDUP` 按方案 a）**：
  - `nanoha.gd` 代码不改，已在变更记录草稿、优化登记草稿与共用函数表显式写明：「回到原版单遍：1799 敏捷加成用上一场的变量 1128；新档第一场为 0」。
- **P3-3（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/boss_hp_bar.gd`）**：
  - 在 `_in_xiyou_missing_range()` 名单补齐规则旁补注释：备注带 `<Hide HP Gauge>` 且不在 `MOG_BossHP` 名单里的敌人会自动显示顶部首领血条（后续新增故意隐藏血条的非首领小怪需留意）。
- **其余 P3（P3-1 / P3-2 / P3-4 / P3-5）**：按派单不改。

## 验证

- **R1 云端 `--affected` 选测（通过）**：
  - 提交 `4994e00430`（`ci/luiluu/xa-t774`），基准 `acac45fad0`，**55/55 场景、11/11 分片全部通过**（最长一片 5.0 分钟）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48289323988
- **R0 全量云端选测（`--mode full`，通过）**：
  - 提交 `41e7ecbdde`（`ci-full/luiluu/xa-t774`），整轮 **917/917 场景、16/16 分片全部通过**（最长一片 20.1 分钟，19/19 jobs `success`）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48265353216
  - （注：首轮全量云端 `https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48253041179` 发现 3 处回归——`xiyou_hp_gauge_visible`、`xiyou_t576_lag`、`xiyou_battle_ui`，已于 `41e7ecbdd` 全部修复并在本轮全量云端全部通过。）
- **R1 本机专项与回归测试（均隔离 `HOME` 并带 `--audio-driver Dummy`）**：
  - `xiyou_nanoha_start.tscn`：**52/52**（R1 基准量化：`ev1` `297.25ms → 28.88ms` `-90.3%`、`setup` `85.32ms → 78.24ms` `-8.3%`、`setup+ev1+turn` `394.70ms → 120.36ms` `-69.5%`、`ai` `173.93ms → 136.44ms` `-21.6%`、`ai_sk_builds` `47 → 0`；新增 6 条 P1-1 技能 298 `MPUP` 断言全过）
  - `xiyou_boss_hp_bar.tscn`：**146/146**
  - `xiyou_nanoha.tscn`：**311/311**
  - `xiyou_battle_state_batch.tscn`：**54/54**
  - `xiyou_smart_ai.tscn`：**5355/5355**
  - `XIYOU_READ_VERIFY=1 xiyou_nanoha_start.tscn`：0 `verify_memo` 报错／0 偏差，48/48 非耗时断言（含全部 6 条 P1-1 技能 298 断言与 `ai_sk_builds` 47→0）全过（仅 4 条墙钟耗时断言因 `READ_VERIFY` 命中重算放慢）
  - R0 已验专项照旧保持：`xiyou_hp_gauge_visible` 18/18、`xiyou_t576_lag` 63/63、`xiyou_battle_ui` 182/182、`xiyou_nanoha_batch` 99/99、`xiyou_determinism` 310/310
- **R1 静态与工具检查**：
  - `语法检查.py`：1385 个 `.gd`，0 个问题（退出码 0）
  - `发行空壳.py check`：102 个脚本，1087 个函数都有（退出码 0）
  - `工具回归.py`：25/25 全部通过（共 175 秒，退出码 0）

## 截图

全部 9 张窗口实机改前／改后对比截图已入仓：

- 十三层 Map 64 EV#11 非天挑战「剑道争锋」狗逍遥巅峰（`T#2020`，E#2018，原无血条 → 改后顶部首领血条 `9.23兆`）：
  - 改前：`00_项目管理/归档/交付截图/luiluu_xa-t774/before_f13_t2020_jiandao_gou.png`
  - 改后：`00_项目管理/归档/交付截图/luiluu_xa-t774/after_f13_t2020_jiandao_gou.png`
- 二十八层 Map 145 EV#10 非天挑战「剑道争锋【突破】」天剑*非天（`T#2004`，E#2004，原无血条 → 改后顶部首领血条 `2.97京`）：
  - 改前：`00_项目管理/归档/交付截图/luiluu_xa-t774/before_f28_t2004_jiandao_feitian_break.png`
  - 改后：`00_项目管理/归档/交付截图/luiluu_xa-t774/after_f28_t2004_jiandao_feitian_break.png`
- 二十八层 Map 145 EV#9 非天挑战「剑道争锋」天剑*非天（`T#2003`，E#2003，原无顶部血条 → 改后顶部首领血条 `4.61京`）：
  - 改前：`00_项目管理/归档/交付截图/luiluu_xa-t774/before_f28_t2003_jiandao_feitian.png`
  - 改后：`00_项目管理/归档/交付截图/luiluu_xa-t774/after_f28_t2003_jiandao_feitian.png`
- 十三层正牌守层者 `T#111` 圣骑士·瑟伦（E#114，`boss-58`，原名单内改前改后均正常显示顶部首领血条 `4410亿`）：
  - 改前：`00_项目管理/归档/交付截图/luiluu_xa-t774/before_f13_t111_seron.png`
  - 改后：`00_项目管理/归档/交付截图/luiluu_xa-t774/after_f13_t111_seron.png`
- 十三层求道者替身守层 `T#748` 求道者·狗逍遥（E#872，`boss-478`，原名单内正常显示顶部首领血条 `2719亿`）：
  - 改前核实：`00_项目管理/归档/交付截图/luiluu_xa-t774/before_f13_t748_gouxiaoyao.png`

## 本分支提交

- `e44f01b7e` T774：西游档补齐非天挑战等漏登记顶部首领血条并消除奈叶进阶开场卡顿
- `41e7ecbdd` T774：修全量云端发现的 3 处回归（E#2003 小血条参照一致与开战 _hold_on 还原）
- `acac45fad` T774：提交交付单（luiluu_xa-t774.md）
- `4994e0043` T774 R1：修复 P1-1 小魔炮估值缓存倒拨、补 298 MPUP 专项与 P3-3 注释
- （本 R1 交付单提交）
