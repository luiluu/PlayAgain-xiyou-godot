# 交付：luiluu/t707

- 车道／工作者：T707 西游档贝吉特极意功盖掉生门追加（小A，Gemini 4 Neon＋high，职级 P8）
- 状态：可合并
- 依据：Kyo 12-05 点名修；T705 报告 `协作交接/核查报告/T705_生门追加排查.md`「贝吉特在场」与「预约时序与修法建议」两节；公共规矩 v1.8＋附则 A。

## 变更记录草稿

### 2026-12-05 【小A·T707·未经审查】西游档行动序列补原版预约检查点，修贝吉特极意功盖掉生门追加（dev.待定）
- 玩家可见：西游档中贝吉特开启自在极意功或自我极意功在场时，云霄使用黄庭甘露或黄庭圣经治疗不再因极意功公共事件覆写单槽而丢失九曲黄河阵·生门追加，极意功触发与生门追加均正常生效。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/action_sequence.gd`：新增 `XActionSequence.SEQ_CE_CHECKPOINT`（默认 `true`，仅西游档 `not XTianqi.active(logic.state)` 生效，天启篇零改动；`false` 回退）。在非强制行动（`forcing == false`）的行动序列中，每条指令后通过 `logic.flush_seq_state_reserves()` 将状态脚本新写入的预约即时转入单槽，并在段间切换与 YEP 让帧指令（`WAIT`／`WAIT FOR …`／`CLEAR BATTLE LOG`／`DISPLAY ACTION`／角色 `PERFORM ACTION` 等）处运行预约检查点 `_checkpoint()`，使 `ACTION EFFECT` 触发的 1721/1722 在 `finish` 段 `ACTION COMMON EVENT` 写 1219 前交给解释器执行并清空单槽；同一检查点内多次写入维持单槽后写覆盖；检查点产生的事件记录接在 `seq_end` 之后，保证逐段演出（`XBattleStream`）与同步结算同一顺序且前缀零失配。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd`：`execute()` 向 `XActionSequence` 传入 `forcing` 守卫（强制行动不走序列内检查点，同 YEP `_processingForcedAction`）；新增 `flush_seq_state_reserves()` 与 `run_seq_ce_checkpoint()`，复用 `XBattleEventRunner` 并保存／恢复 `_check` 与 `XImportedBalance.acting_battler()` 上下文，不在序列中途挂起 `_waiting`。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/battle_common_event.gd`：新增 `direct_reserved(logic)` 读取当前单槽而不触发 `battle_ce_after` 递补。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/state_effects.gd`：新增 `has_reserves()` 零分配判断状态预约队列非空。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t707_seq_ce.gd`、`tests/xiyou_t707_seq_ce.tscn`：新增 177 条回归断言，覆盖贝吉特自在／自我极意功 × 前后手 × 甘露／圣经 × 手动／自动顺序表／智能 AI、正式战斗场景逐段演出 vs 同步结算一致性、单槽覆盖、强制行动守卫、开关回退复现修前缺陷与天启篇隔离。

## 验证结果

- **语法与静态检查**：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1339 个 `.gd`，0 个问题，退出码 0。
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：100 个脚本，1015 个函数都有，退出码 0。
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：24/24 全部通过（含回退开关覆盖），退出码 0。
- **本机单跑专项（`--headless --audio-driver Dummy`，临时 HOME，`XTestMode` 关闭）**：
  - `tests/xiyou_t707_seq_ce.tscn`：`177/177` 通过，退出码 0。
  - `tests/xiyou_yunxiao_heal.tscn`：`185/185` 通过，退出码 0。
  - `tests/xiyou_battle_common_events.tscn`：`95/95` 通过，退出码 0。
  - `tests/xiyou_battle_common_event_child.tscn`：`13/13` 通过，退出码 0。
  - `tests/xiyou_nanoha.tscn`：`311/311` 通过，退出码 0。
  - `tests/xiyou_vegeta_tune.tscn`：`41/41` 通过，退出码 0。
  - `tests/xiyou_action_sequence.tscn`：`117/117` 通过，退出码 0。
  - `tests/xiyou_battle_stream.tscn`：`44/44` 通过，退出码 0。
  - `tests/xiyou_tianqi_brand_realm.tscn`：`84/84` 通过，退出码 0。
- **T705 同套 28 场原版 v0.62.12 vs Godot 正式战斗场景对照**：
  - 矩阵：7 组（贝吉特不在场／在场未选极意功先后手／自我极意功先后手／自在极意功先后手）× 2 招（39 级黄庭甘露 5567、50 级黄庭圣经 5571）× 2 路径（手动、自动顺序表）＝ 28 场，使用 `XBattleScene` 逐段演出（`PER_SEGMENT = true`），`XTestMode.enabled() == false`、`unlocked() == false`。
  - 冻结原版 v0.62.12：28/28 场均 `forced5572 = 1`、敌方挂 1062；自我组 1722 先于 1219 执行、自在组 1721 先于 1219 执行。
  - Godot 修前回退态（`SEQ_CE_CHECKPOINT = false`）：12 场一致（不在场与未选极意功），16 场差异（自在／自我极意功全部 16 场 `forced5572 = 0`、敌无 1062）。
  - Godot 修后态（`SEQ_CE_CHECKPOINT = true`）：28/28 场均 `forced5572 = 1`、敌方挂 1062，自我组云霄治疗后 `var 1543 == 1`、自在组 `var 1590 ∈ [1, 100]`，`stream_mismatches = 0`，**16 场差异归零，其余 12 场结果不变**。
- **云端选测（`gh run watch 47495236654 --exit-status` 前台等完）**：
  - 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47495236654
  - 提交：`035057c8fd`（`ci/luiluu/t707`，基准 `ac159a27ec`），结论 `success`，410 个场景、16 片全部通过（最长一片 12.9 分钟），零失败。
  - 注：首跑 `47492802724`（提交 `153cae6ce`，基于已被回退的本地 `ad0df72df`）456/457 通过，唯一失败 `xiyou_tianqi_brand_realm.tscn` 为主线旧红灯（已由 `main` 上的 T710 修复）；重放至最新 `main`（`bb6a27639`）后 `47495236654` 410/410 全绿。

## 交接板

- 下一步：无（等待甲档交叉核查与总装合并）。
- 用户试玩说明：西游档贝吉特开极意功在场时，云霄使用黄庭甘露／黄庭圣经不再吞掉九曲黄河阵·生门追加，且极意功正常叠层／掷骰。
- 需要用户决定：无。

## 进度账

- 西游档移植缺陷修复：补齐行动序列内预约检查点，不改主表百分比。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XActionSequence.SEQ_CE_CHECKPOINT`（新增回退开关） | 2 处生产＋5 处专项（`git grep -n 'SEQ_CE_CHECKPOINT' -- '*.gd'`） | 默认 `true` 且经 `not XTianqi.active(logic.state)` 仅限西游档；`false` 回退修前，已由 `tests/xiyou_t707_seq_ce.gd` 双态验证。 |
| `XActionSequence.run`／`_run_list`／`_command` | 2 处生产调用（`git grep -nE '(\.|\b)run[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd' '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_skills.gd'`，实际序列调用：`battle_logic.gd:2735`、`tianqi_skills.gd:2378`） | `battle_logic.gd:2735` 为西游／天启主序列入口，传入 `seq.forcing = forcing`，天启档由 `not XTianqi.active` 零改动；`tianqi_skills.gd:2378` 仅天启篇调用，不受影响；无状态预约时不改 `battle_ce`（保 `xiyou_battle_common_events`、`xiyou_battle_common_event_child`、`xiyou_nanoha` 既有语义）。 |
| `XBattleLogic.execute` | 13 处（`git grep -nE '[^[:alnum:]_]execute[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/**/*.gd'`） | 未改签名，仅向 `XActionSequence` 透传既有 `forcing` 参数；全部 13 处调用方行为兼容。 |
| `XBattleLogic.flush_seq_state_reserves`／`run_seq_ce_checkpoint`（新增） | 各 1 处生产调用（`git grep -nE 'flush_seq_state_reserves|run_seq_ce_checkpoint' -- '*.gd'`） | 仅由 `XActionSequence` 在西游档非强制序列检查点调用，保存并恢复 `_check` 与 `XImportedBalance` 当前行动者。 |
| `XBattleCommonEvent.direct_reserved`（新增） | 4 处生产调用（`git grep -n 'direct_reserved' -- '*.gd'`） | 只读 `battle_ce` 槽位、不触发 `battle_ce_after` 递补，不改既有 `reserved`／`take` 语义。 |
| `XStateEffects.has_reserves`（新增） | 1 处生产调用（`git grep -n 'has_reserves' -- '*.gd'`） | 只读判断 `_reserves` 非空，不改 `take_reserves` 语义。 |

## 待交叉核查

甲档战斗核心文件（请核查方重点复核）：
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/action_sequence.gd`
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd`
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/battle_common_event.gd`
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/state_effects.gd`

## 本分支提交

- `035057c8f` T707 西游档行动序列补原版预约检查点，修贝吉特极意功盖掉生门追加
- 交付单入仓提交（见 `git log`）
