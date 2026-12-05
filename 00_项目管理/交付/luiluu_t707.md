# 交付：luiluu/t707

- 车道／工作者：T707 西游档贝吉特极意功盖掉生门追加（R1 返修；小A，Gemini 4 Neon＋high，职级 P8）
- 状态：可合并
- 依据：Kyo 12-05 点名修；T705 报告 `协作交接/核查报告/T705_生门追加排查.md`「贝吉特在场」与「预约时序与修法建议」两节；小o 核查报告 `协作交接/核查报告/T707_小o核.md`（P1-1、P2-1）；公共规矩 v1.8＋附则 A。

## 变更记录草稿

### 2026-12-05 【小A·T707·未经审查】西游档行动序列补原版预约检查点，修贝吉特极意功盖掉生门追加并返修序列内嵌套 339 上下文与演出顺序（dev.待定）
- 玩家可见：西游档中贝吉特开启自在极意功或自我极意功在场时，云霄使用黄庭甘露或黄庭圣经治疗不再因极意功公共事件覆写单槽而丢失九曲黄河阵·生门追加，极意功触发与生门追加均正常生效；多段攻击触发序列内反击（如肉山乱拍命中张三丰太极反击）按实际结算顺序逐段交替演出且无脚本错误。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/action_sequence.gd`：
  - 新增 `XActionSequence.SEQ_CE_CHECKPOINT`（默认 `true`，仅西游档 `not XTianqi.active(logic.state)` 生效，天启篇零改动；`false` 回退）。在非强制行动（`forcing == false`）的行动序列中，每条指令后通过 `logic.flush_seq_state_reserves()` 将状态脚本新写入的预约即时转入单槽，并在段间切换（`setup` 之后）与 YEP 让帧指令处运行预约检查点 `_checkpoint()`，使 `ACTION EFFECT` 触发的 1721/1722 在 `finish` 段 `ACTION COMMON EVENT` 写 1219 前交给解释器执行并清空单槽；同一检查点内多次写入维持单槽后写覆盖。
  - **R1 返修（P2-1）**：去掉 `_event_logs` 末尾延后追加，改为维护 `_seq_open` 标记；检查点产生非空事件记录时先收束外层当前 `seq_end`（若仍在首段 `XSequencePlayer` 块内），再按实际结算顺序原位写入 `logs`，并在检查点导致中止／游戏结束或行动者死亡且战斗结束时提前中断后续攻击段，使肉山乱拍 3 段命中与张三丰太极反击严格交替，同时保持 `XBattleStream` 逐段流与同步结算一致且零前缀失配。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd`：
  - `execute()` 向 `XActionSequence` 传入 `forcing` 守卫（强制行动不走序列内检查点，同 YEP `_processingForcedAction`）；新增 `flush_seq_state_reserves()` 与 `run_seq_ce_checkpoint()`，复用 `XBattleEventRunner`，不在序列中途挂起 `_waiting`。
  - **R1 返修（P1-1）**：新增 `_save_seq_action_context()` 与 `_restore_seq_action_context()`，在 `run_seq_ce_checkpoint()` 执行解释器与嵌套 339 强制行动前后保存并恢复外层 `_check`、`XImportedBalance.acting_battler()`、`nanoha_frame`、`_burn_armed`、`_action_resources`、`_last_receiver`、`_reflecting`、`pending_force` 及全部西游专属模块施放帧（`XGarou`、`XRaven`、`XYunshang`、`XBlackFlash`、`XSukuna`、`XToji`、`XTusu`、`XXuanBattle`、`XGuyu`、`XZhenhuo`、`XYomiJingliu`、`XMira`、`XHeartsteel`、`XHubris`、`XLiuying`、`XBinding`、`xrace`、`xalien`、`xcat`），消除张三丰太极反击嵌套 339 清空外层 `nanoha_frame` 导致 `XNanoha.finish` 访问缺失 `targets` 报错的问题。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/battle_common_event.gd`：新增 `direct_reserved(logic)` 读取当前单槽而不触发 `battle_ce_after` 递补。
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/state_effects.gd`：新增 `has_reserves()` 零分配判断状态预约队列非空。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t707_seq_ce.gd`、`tests/xiyou_t707_seq_ce.tscn`：扩至 189 条回归断言，除首轮 177 条贝吉特／云霄／单槽／强制守卫／回退／天启隔离用例外，R1 新增张三丰真·太极拳自然挂 2007 太极反击遇萌萌怪普攻、奈叶在场进攻太极保留外层 `nanoha_frame.targets` 并正常结算共享击杀、肉山乱拍 3 段无界面及正式 `XBattleScene` 同步与逐段流严格交替反击回归。

## 验证结果

- **语法与静态检查（R1 改后实跑）**：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1335 个 `.gd`，0 个问题，退出码 0。
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：99 个脚本，1006 个函数都有，退出码 0。
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：24/24 全部通过（共 148 秒），退出码 0。
- **本机单跑专项（R1 改后串行实跑，每次跑前 `ps` 确认整机 Godot 进程 0～1 个，统一 `--headless --audio-driver Dummy`、临时 HOME、`XTestMode` 关闭，显式校验无 `SCRIPT ERROR`／`Invalid access`／`USER ERROR`）**：
  - `tests/xiyou_t707_seq_ce.tscn`：`189/189` 通过，退出码 0，脚本错误 0。
  - `tests/xiyou_nanoha.tscn`：`311/311` 通过，退出码 0，脚本错误 0。
  - `tests/xiyou_yunxiao_heal.tscn`：`185/185` 通过，退出码 0，脚本错误 0。
  - `tests/xiyou_battle_common_events.tscn`：`95/95` 通过，退出码 0，脚本错误 0。
  - `tests/xiyou_battle_common_event_child.tscn`：`13/13` 通过，退出码 0，脚本错误 0。
  - `tests/xiyou_action_sequence.tscn`：`117/117` 通过，退出码 0，脚本错误 0。
  - `tests/xiyou_battle_stream.tscn`：`44/44` 通过，退出码 0，脚本错误 0。
  - `tests/xiyou_vegeta_tune.tscn`：`41/41` 通过，退出码 0，脚本错误 0。
- **T705 同套 28 场原版 v0.62.12 vs Godot 正式战斗场景对照（R1 改后复跑）**：
  - 矩阵：7 组（贝吉特不在场／在场未选极意功先后手／自我极意功先后手／自在极意功先后手）× 2 招（39 级黄庭甘露 5567、50 级黄庭圣经 5571）× 2 路径（手动、自动顺序表）＝ 28 场，使用 `XBattleScene`（`XTestMode.enabled() == false`、`unlocked() == false`）。
  - 冻结原版 v0.62.12（`mv_oracle/.sandbox/t707-co-review/vegeta.cjs`）：`MV_RESULT=31/31`（主矩阵 28/28 场均 `force=1`、敌方挂 1062；自我组 1722 先于 1219 执行、自在组 1721 先于 1219 执行）。
  - Godot R1 实跑（临时探针已清，退出码 0，脚本错误 0）：`MATRIX_28_SUMMARY total=28 on_ok=28 off_match=12 off_diff=16 sync_eq=28`——修前回退态 12 场一致／16 场差异；修后态逐段流 28/28 全过且与同步结算 28/28 完全一致，`stream_mismatches = 0`，**16 场差异归零，其余 12 场结果不变**。
- **云端选测（R1 改后，`gh run watch 47505477631 --exit-status` 前台等到跑完）**：
  - 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47505477631
  - 提交：`218eeb23ba`（`ci/luiluu/t707`，基准 `ecf6806e48`），结论 `success`，405 个场景、16 片全部通过（最长一片 13.3 分钟），零失败。

## 交接板

- 下一步：无（R1 返修完成，等待复核与总装合并）。
- 用户试玩说明：西游档贝吉特开极意功在场时，云霄使用黄庭甘露／黄庭圣经不再吞掉九曲黄河阵·生门追加，且极意功正常叠层／掷骰；张三丰太极反击面对多段攻击按实际结算顺序逐段交替反击，无脚本报错。
- 需要用户决定：无。

## 进度账

- 西游档移植缺陷修复：补齐行动序列内预约检查点并完善嵌套 339 上下文与原位演出顺序，不改主表百分比。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XActionSequence.SEQ_CE_CHECKPOINT`（新增回退开关） | 8 处命中（`git grep -n 'SEQ_CE_CHECKPOINT' -- '*.gd'`） | 默认 `true` 且经 `not XTianqi.active(logic.state)` 仅限西游档；`false` 回退修前，已由 `tests/xiyou_t707_seq_ce.gd` 双态验证。 |
| `XActionSequence.run`／`_run_list`／`_command`／`_checkpoint` | 2 处生产调用（`git grep -nE '(\.|\b)run[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd' '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_skills.gd'`，实际序列调用：`battle_logic.gd:2853`、`tianqi_skills.gd:2378`） | `battle_logic.gd:2853` 为西游／天启主序列入口，传入 `seq.forcing = forcing`，天启档由 `not XTianqi.active` 零改动；`tianqi_skills.gd:2378` 仅天启篇调用，不受影响；无非空事件记录时保持单块 `seq_phase…seq_end` 不变，有非空事件记录（如 339 反击）时先收束 `seq_end` 再按结算顺序原位写入。 |
| `XBattleLogic.execute` | 13 处（`git grep -nE '[^[:alnum:]_]execute[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/**/*.gd'`） | 未改签名，仅向 `XActionSequence` 透传既有 `forcing` 参数；全部 13 处调用方行为兼容。 |
| `XBattleLogic.flush_seq_state_reserves`／`run_seq_ce_checkpoint`／`_save_seq_action_context`／`_restore_seq_action_context`（新增） | 9 处命中（`git grep -nE 'flush_seq_state_reserves|run_seq_ce_checkpoint|_save_seq_action_context|_restore_seq_action_context' -- '*.gd'`） | 仅由 `XActionSequence` 在西游档非强制序列检查点调用；执行解释器与嵌套 339 前后完整保存并恢复外层行动上下文（含 `nanoha_frame` 与各专属模块施放帧）。 |
| `XBattleCommonEvent.direct_reserved`（新增） | 16 处命中（`git grep -n 'direct_reserved' -- '*.gd'`） | 只读 `battle_ce` 槽位、不触发 `battle_ce_after` 递补，不改既有 `reserved`／`take` 语义。 |
| `XStateEffects.has_reserves`（新增） | 3 处命中（`git grep -n 'has_reserves' -- '*.gd'`） | 只读判断 `_reserves` 非空，不改 `take_reserves` 语义。 |

## 待交叉核查

甲档战斗核心文件（请核查方重点复核）：
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/action_sequence.gd`
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd`
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/battle_common_event.gd`
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/state_effects.gd`

## 本分支提交

- `035057c8f` T707 西游档行动序列补原版预约检查点，修贝吉特极意功盖掉生门追加
- `ecf6806e4` T707 交付单入仓：记录 28 场 MV 对照与云端选测 47495236654 通过结果
- `218eeb23b` T707 R1 返修：序列检查点保存恢复外层上下文（P1-1）并按结算顺序原位记录反击（P2-1）
- R1 交付单入仓提交（见 `git log`）
