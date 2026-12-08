# 交付：luiluu/t725

- 车道／工作者：T725 量数脚本失败即退与锁回收（小A，Neon＋high，P8；乙档工具卡，由小o 换家核）
- 状态：可合并

## 变更记录草稿

## 2026-12-08 【小A·未经审查】T725 量数脚本公共化（失败即退、失效锁回收、整机 Godot≤4、基线指纹）与五处测试脚手架修正（dev.待定）

- 查重：`git log github/main --oneline | grep -iE 'run\.sh|量数|ablation|t725|公共'` 确认无重复实现；分支 `luiluu/t725` 从含 dev.1049 与 `t720` 的 `main`（`1dcaf51a6`）起；全程只改 `tests/` 与工具脚本，未改动任何游戏运行代码（`modes/`、`scenes/`、`data/` 零改动）。
- 1 & 2. 量数公共脚本 `03_再刷重制_Godot/07_开发环境/量数公共.sh`（Bash 3.2 与 Zsh 双兼容，可 `source` 也可直接子命令执行），并新增 20 项单元测试 `03_再刷重制_Godot/07_开发环境/测试量数公共.py`，已接入 `检查.sh`（tools 组）与 `工具回归.py`（GATE）：
  - **失效锁回收**：启动锁目录写入实际子进程 PID（`exec sh -c 'echo $PPID'`，避免 Bash 3.2 子 shell 共享 `$$`）与唯一 `token`，通过二级原子锁 `${LOCKDIR}.reclaim` 序列化回收 `kill -9` 残留的死 PID 锁、超宽限期空锁及失效残留预留槽（绝不误删 `godot_pid` 仍存活的孤儿槽）；活锁绝不被抢占。
  - **整机 Godot 计数与硬上限 4**：严格用 `pgrep -x Godot` 计数（不计 `zsh`/`bash` 外壳；`pgrep` 退出码非 0/1 或输出非数字、或预留槽目录不可枚举／无读写遍历权限时均视为「未知／满」故障，`godot-count`/`effective-count` 非零退出不伪报 0，`bench_run_godot` 重试超限后以退出码 9 拒绝启动）；搭配跨车道启动预留目录 `${BENCH_LOCKDIR}.slots`，由即将 `exec` 为 Godot 的同 PID 子进程先原子落盘 `godot_pid=$$` 并复检锁 `token` 确认启动锁仍归本轮持有后才 `exec` Godot，按「`pgrep -x Godot` 可见集合 ∪ 活跃预留槽位」去重计数，硬保证整机并发（含慢启动、并发突发与 PID 提交前 `kill -9` 启动器）任何时刻恒 ≤ 4；启动器异常退出后，子进程存活期间预留槽持续生效，退出后由下一次扫描／失效锁回收自动清理。
  - **任一子进程失败即非零退出**：所有调用强制 `--headless --audio-driver Dummy` 与每进程独立临时 `HOME`（退出自动清理）；`--out` 必须是本次新写出的普通文件（开跑前即拒绝目录、指向目录的符号链接与尾部斜杠路径），经本次专用暂存目录 `.bench_stage_<pid>_XXXXXX/<basename>` 写入，校验退出码、`SCRIPT ERROR`（退出码 5）、`VP_TEST_MODE|.*isolated=true|VP_TEST_MODE_REFUSE`（退出码 6，顺手修正原 T692 `run.sh` 把正常 `isolated=false` 当异常的口径反转）、本次非空普通文件产出（退出码 4）及严格 RFC JSON 解析（退出码 8，拒绝坏 JSON／截断／`NaN`）全部通过后再经 `bench_publish_file`（`os.replace`＋发布后 `lstat` inode 核验）精确原子发布到目标路径，绝不把文件放进已有目录、绝不误认残留旧文件或覆盖合法旧结果；并行队列 `bench_run_parallel` 任一子进程失败即停止派发后续任务，等在途任务收尾后返回非零退出码，不再打印 `ALL_DONE`。
  - **开跑前基线指纹校验**：`bench_fp_check` 核对 git 提交、工程有效性及逐文件 SHA-256，变量全部使用 `${var}` 花括号展开，避免 macOS Bash 3.2 在 `LC_ALL=C` 等环境下把紧邻中文全角括号的 `$rev（` 误读为未定义变量。
- 3 & 5a. T692 与 T678 脚本改用公共版本并实机回归：
  - `00_项目管理/归档/交付截图/luiluu_t692/量数/run.sh`：改为 `#!/usr/bin/env bash` + `set -euo pipefail` + `量数公共.sh`，开跑前校验基线指纹（3 份），改用 `bench_run_parallel` + `量数公共.sh run` 调度，子进程失败即非零退出且不打 `ALL_DONE`。
  - `00_项目管理/交付截图/luiluu_t678/T678_量数/r1/run_r1.sh` 与 `r2/run_r2.sh`：改用 `量数公共.sh` 的 `bench_fp_check`（含 `${rev}` 花括号展开修正）与 `bench_run_godot`（R2 补齐开跑前基线指纹校验）。
- 4. T680 `batch_sum` 过滤与 `alien_battle.gd:1401` 核查结论：
  - `tests/virtual_player/t680_runeword_ablation.gd`：将 `batch_sum` 累加挪至三态判过滤 `kept` 之后，仅累加有效场（`state != "aborted"`），与 `summary` 口径一致。
  - **`alien_battle.gd:1401`（连命词缀 `_shield_loss`）只查不改结论**：**需要走原生护盾来源钩子**（另案在战斗代码改动时补齐）。核查链路如下：
    1. 天启篇确实存在 `lifelink` 连命词缀（`modes/xiyou/tianqi_data/alien_gear.json:39` 与 `rewards.json:60,66` 瘟疫线奖励「共生」），因此与 2M 符文之语「坚不可摧」（`XTianqiRunewordSigs`）可同场出现。
    2. 常规 `execute_hp_damage`（`battle_logic.gd:3793`）会先调 `t.absorb_shield(value)`，已走 `battler.gd:357-358` 的 `XTianqiRunewordSigs.on_native_shield_absorbed(self, absorb, shield)`；公开 `XResourceContext.gain(b, "hp", -dmg)`（`resource_context.gd:130-143`）已先调用 `XShieldLedger.hp_gain` 扣减账本护盾，但当剩余负 HP 变化以 `_hp_resolving == 0` 进入 `resource_context.gd:171` → `XAlienBattle.route_life_gain` 的连命分支（`alien_battle.gd:1422-1424`）并实际进入 `_shield_loss(b, amount)` 且角色仍有原生护盾时（如 `XAlienBattle.gain_hp_outside` 的腐蚀／镜骸反噬／事件扣血，以及状态效果／行动序列直接扣血；**不含嫁祸对保护者的转发**，因其转发前会递增 `_hp_resolving`，递归 `ctx.gain` 在 `alien_battle.gd:1409` 早退），`_shield_loss` 直接执行 `b.shield -= take`（`alien_battle.gd:1401`），绕过 `battler.gd:358` 的 `on_native_shield_absorbed`。
    3. 后果：该路径打穿连命角色身上的「坚不可摧」原生护盾时，既不会触发本回合承伤 `-20%`，也会让 `st.native_shields[b]` FIFO 队列与 `b.shield` 脱节。
    4. **P2-1 已另开战斗代码卡处理（不在 T725 修改）**：建议在该卡中于 `alien_battle.gd:1401` 后补齐与 `shield_ledger.gd:230-231`（`absorb_race`）同口径的来源钩子：`if take > 0.0 and b is XActor and XTianqiRunewordSigs.on(): XTianqiRunewordSigs.on_native_shield_absorbed(b, take, float(b.shield))`（公开 `gain` 入口在 `resource_context.gd:141` 已先调用 `XShieldLedger.hp_gain`，无需重复前置）。本单按底线不改战斗代码。
- 5b & 5c. `tests/virtual_player/t678_growth_artifact_bench.gd`：
  - `HitLogic._execute_hp_damage`（原 `:108`）：不再把 `value - loss`（含破盾减半比例与导入倍率）当常数护盾吸收扣减，改为在 `super._execute_hp_damage` 前记录 `shield0 = maxf(0.0, float(t.shield))`，按同套管线对 `v_no = value / ratio` 复算 `XImportedBalance.reduced` 与原生护盾吸收／破盾减半（`floorf(maxf(0.0, v_no - shield0) * (1.0 - red))`），并在 `--mode=selftest` 新增第 ⑤ 项带盾目标真打对照断言 `shielded_base_eq_real_unbuffed_hit`。
  - `_pick_phys_team`（原 `:270`）：当指定 `--dps-actor` 未在前 8 支阵容找到时，返回空字典 `{}`，由 `_run_slot_suite` 与 `_run_selftest` 清理临时文件后立即 `get_tree().quit(2)` 非零退出，不再静默回退到 `list[0]`。
- 6. `tests/xiyou_nanoha_batch.gd`：
  - 原 `erudition.511`（`:239`）直接用 5705（`hitType == 0` 必中），不满足 `XStateEffects._erudition_establish_1450` 的 `hit_type in [1, 2]` 条件导致智识 1450 从未触发。
  - `_play` 现支持 `skill_patch`，`erudition.511` 改为使用 `hitType = 2` 的技能副本，并新增 `_erudition_1450_executes()` 显式断言智识附伤真正执行（`off` 补段数 `> 510` 且大于无 1450 对照）、`all` 总弹字封顶 96、附伤扣血与 `record_hp` 完整生效。
- 7. `tests/virtual_player/t721_suit_fixed_bench.gd`：
  - 新增 `_validate_fights`，在退出判定（`:329`）补齐逐场失败断言并纳入 `ok_all`（失败退出码 1）：逐场非 `aborted`、胜／负／超时三态互斥完备、回合处于 `[1, max_turns]` 且超时必满 `max_turns`、`belt_135` 无旧减益；对照臂 `yinmo_ctrl`/`belt_135` 回魔触发与回魔量必为 0；`yinmo_24` 满足 `0 <= mp_actual <= mp_raw`、触发次数与 `mp_raw > 0` 一致、所有胜场必触发且 `mp_raw > 0`，含 C 档时胜场与实回总量必 `> 0`。
- 8. `tests/virtual_player/t720_rw_debuff_shield_ablation.gd`：
  - 在不动游戏战斗代码的前提下，新增 `T720Logic extends AblationLogic` 覆写 `sequence_buff`：仅当效果 32 实际加深弱化层数（`buffs[pid]` 变化）或延长回合（`buff_turns[pid]` 变化）时保留 `_wire_landed`，对「已满层且未续时」的空操作清除 `_wire_landed`（不虚报 `debuff_param_applied` 与 `debuff_param_flipped`），单独计入 `debuff_param_capped_noop` 并在汇总表、JSON 与注释中明注口径；同时将 `wire_sum`/`total_wire` 累加移至 `kept` 过滤中止场之后，并补 `--selftest` 自检验证。

## 验收逐条实测

| 验收条 | 验证命令／方式 | 实测结果 |
| --- | --- | --- |
| 1. 公共化（失效锁回收、失败即退不打 `ALL_DONE`、基线指纹） | `python3 -m unittest 03_再刷重制_Godot/07_开发环境/测试量数公共.py -v` | 17/17 全过（16.34s）：真实 `SIGKILL` 杀持锁子进程后自动识别并回收失效锁；超宽限空锁回收；活锁不抢占；`exit!=0`／`SCRIPT ERROR`(5)／`isolated=true`(6)／缺新 JSON(4)／坏 JSON(8) 全部非零退出；旧文件残留同名重跑绝不误认、不覆盖旧值且仅在解析合法后原子发布；并行队列及 T692 `run.sh` 失败即停不派后续且不打 `ALL_DONE`；基线指纹匹配通过、篡改返 3 |
| 2. 整机 Godot 计数用 `pgrep -x Godot`、上限 4 | `测试量数公共.py`（`test_pgrep_x_godot_gate_waits_when_4_running`、`test_pgrep_error_treated_as_unknown_not_zero`、`test_slow_startup_race_hard_caps_at_4`、`test_concurrent_burst_hard_caps_at_4_with_slot_reservation`、`test_orphaned_slot_after_sigkill_protects_until_child_exits`） | 假 `pgrep` 严格校验 `-x Godot`（不计 zsh/bash）；`pgrep` 出错（exit=3／非数字输出）时 `godot-count` 非零不报 0、`run` 拒绝启动退 9，瞬时失败后重试恢复；慢启动（含核查原时序 2.2s 间隔／2.8s 延迟／3.0s 存活）与 6 并发突发均由跨车道预留槽硬控 ≤ 4（峰值 4、不冲 5）；`SIGKILL` 孤儿预留槽保活至子进程退出后自动回收 |
| 3. T692、T678 改用公共版本各回归一次 | T692 正向（`TPLS=C FLOORS=31 LNS=war SEEDS=1 TEAMS_OVERRIDE=1 MAX_TURNS_OVERRIDE=10`）＋T692 注入失败退出；T678 R1 指纹拒跑＋正向（`LC_ALL=C`）；T678 R2 正向（含 `selftest_C30`＋`slot_C30_dps`） | T692 正向：`指纹通过（3 份）` → `DONE C_31 exit=0 err=0 vp_bad=0` → `ALL_DONE`；T692 失败注入：`rc=7`、`has_ALL_DONE=0`；T678 R1 指纹不符拒跑：`rc=3`（`gear_table.json ≠ 4f06781e0`）；T678 R1 正向（`LC_ALL=C`）：`指纹通过（5 份）×2` → `DONE slot_C30_dps exit=0` → `ALL DONE`；T678 R2 正向：`指纹通过（5 份）` → `selftest_C30` 与 `slot_C30_dps` 均 `exit=0` → `ALL DONE` |
| 4. T680 `batch_sum` 随 `kept` 过滤；`alien_battle.gd:1401` 只查不改 | `量数公共.sh run` 跑 `t680_runeword_ablation.tscn`（`C f=32 war s1 mt=15`）＋代码核查 | `DONE t680_smoke exit=0 err=0 vp_bad=0`（`batches=2L:49,2M:7,2N:0,2O:2`，由 `kept` 累加）；`alien_battle.gd:1401` 核查结论见上文「需要走来源钩子」，战斗代码零改动 |
| 5. `run_r1.sh` `${rev}`；`t678` 带盾无扬名基准；`:270` 找不到指定输出位非零退出 | `LC_ALL=C` Bash 3.2 跑 `run_r1.sh`；`t678` `--mode=selftest`；`t678` `--dps-actor=999999` | Bash 3.2 `LC_ALL=C` 与 `en_US.UTF-8` 均零报错通过；`T678_SELFTEST actor=95` 11/11 全真（含新增 `shielded_base_eq_real_unbuffed_hit:true`）；`--dps-actor=999999` 明确报 `ERROR: T678 --dps-actor=999999 不在 C 档前 8 支阵容里` 并以退出码 **2** 退出 |
| 6. `xiyou_nanoha_batch.gd:239` `erudition.511` 触发 1450 并断言执行 | `并行测试.py` 跑 `xiyou_nanoha_batch` | `xiyou_nanoha_batch.tscn` **99/99** 全通过（含 `erudition.511` 3 项对照与新增 `erudition.511.extra_executed`、`all_total_96`、`dmg_still_applied`） |
| 7. `t721_suit_fixed_bench.gd:329` 逐场胜负、回合、回魔量补失败断言 | `量数公共.sh run` 全量跑 `t721_suit_fixed_bench.tscn`（A/C 档 × 3 种子 × 3 臂＝18 场） | `DONE t721_full exit=0 err=0 vp_bad=0`；`T721_DONE\|belt_d316_ok=true\|ctrl_eq=true\|fight_ok=true\|fails=0\|elapsed=1241.1s`（18/18 场逐场校验通过，与归档结果逐种子一致：C s1 胜回 6846、C s2 胜回 4120，对照臂全 0） |
| 8. `t720_rw_debuff_shield_ablation` 效果 32 满层且未续时口径修正 | `量数公共.sh run` 跑 `t720_rw_debuff_shield_ablation.tscn --selftest`＋实打 `wire_on`（`C f=32 war s1 mt=15`） | `T720_SELFTEST ok=true` 5/5 全真（满层未续时 40 次评估命中 33 次均归 `noop_cnt=33`，`debuff_param_applied=0`、`debuff_param_flipped=0`；满层续时 `4→6` 正常计 `debuff_param_applied=1`）；实打 `DONE t720_smoke exit=0 err=0 vp_bad=0`（`deb32=0/0/0/0`、`sh=2/+13662`） |

## R1 返修（闭环小o `T725_核查报告.md`）

| 编号 | 返修措施 | 验证结果 |
| --- | --- | --- |
| P1-1 | `量数公共.sh` 的 `bench_run_godot` 改为为每次 `--out` 建独立暂存目录 `${out_dir}/.bench_stage_${self_pid}_XXXXXX/${out_base}`，将 `--out=${stage_out}` 交给 Godot；结束后校验本次非空产出（退出码 4）并经新增 `bench_validate_json` 严格校验 RFC JSON（退出码 8，拒绝坏 JSON／截断／空空白／`NaN`/`Infinity`；顺手避免在 Zsh 下用 `local path` 覆盖 `$PATH`），全部通过才原子 `mv -f` 发布到目标路径，退出 trap 清理暂存目录。 | `测试量数公共.py` 新增 `test_stale_output_not_accepted_and_fresh_output_published`、`test_invalid_json_exits_nonzero_and_blocks_all_done`、`test_t692_run_sh_rejects_stale_and_invalid_json_without_all_done` 全过（Bash 3.2 与 Zsh 双覆盖）；T692 `run.sh` 在已有旧 `C_31.json`/`C_32.json` 下缺新产物退 4、写 `invalid JSON` 退 8，均停派 `C_32`、无 `ALL_DONE`、不污染旧文件。 |
| P1-2 | 1）拆分 `bench_godot_pids`／`bench_godot_count`：`pgrep -x Godot` 退出码 1 才记 0，其余非零退出码或非数字脏输出视为「未知」故障并返回非零；`bench_run_godot` 遇到查询故障按 `BENCH_PGREP_MAX_RETRIES`（默认 3）等待重试，仍失败则释放锁以退出码 9 拒绝启动。2）取消固定宽限猜可见时间，改用跨车道启动预留目录 `${BENCH_LOCKDIR}.slots`：持锁检查 `bench_effective_godot_count`（`pgrep -x Godot` 可见 PID ∪ 活跃未入表预留槽），`< max_godot` 时在锁内先落预留槽再起进程并回填真实 `godot_pid` 后放锁；子进程退出即清理，启动器遭 `SIGKILL` 时预留槽保活至 `godot_pid` 退出后自动回收。 | `测试量数公共.py` 新增 `test_pgrep_error_treated_as_unknown_not_zero`、`test_slow_startup_race_hard_caps_at_4`、`test_concurrent_burst_hard_caps_at_4_with_slot_reservation`、`test_orphaned_slot_after_sigkill_protects_until_child_exits` 全过；另按核查报告原时序（3 外部进程、2.2s 间隔、2.8s 延迟入 `pgrep`、3.0s 存活）复测，观测峰值 `LIVE=4 / VIS=4`，全程未出现 5。 |
| P3-1 | 订正本交付单第 4 节 `alien_battle.gd:1401` 路由说明：明确嫁祸转发给保护者前会递增 `_hp_resolving` 而在 `alien_battle.gd:1409` 早退、不在连命 `_shield_loss` 路径内；明确公开 `XResourceContext.gain` 在 `resource_context.gd:130-143` 已先调用 `XShieldLedger.hp_gain`，移除待补前置账本评估表述。 | 已对照 `alien_battle.gd:1398-1431` 与 `resource_context.gd:130-173` 核实无误。 |
| P2-1 | 连命扣盾绕过坚不可摧来源钩子（`alien_battle.gd:1401`）为既有战斗代码缺陷，不在 T725 修改范围，已由协调另开战斗卡跟进。 | 本分支游戏运行代码保持零改动。 |

## R2 返修（闭环小o `T725_R1_复核报告.md`）

| 编号 | 返修措施 | 验证结果 |
| --- | --- | --- |
| P1-1 | 1）`bench_run_godot` 开跑前校验 `--out`：拒绝已有目录、指向目录的符号链接、尾部斜杠路径及 `.`/`..`（直接退出码 4，不白跑 Godot）。2）取消两处 `mv -f`，改用新增 `bench_publish_file`（`python3` `os.replace`）：精确替换目标路径，若目标在运行期间变为目录则拒绝（退出码 4），并在发布后用 `os.lstat` 核验目标为普通文件且 `(st_dev, st_ino)` 与本次暂存文件一致；同时要求暂存产出本身为普通文件（非目录、非符号链接）。 | `测试量数公共.py` 新增 `test_directory_output_target_rejected_and_blocks_all_done` 全过：覆盖预先存在目录（Bash 3.2 与 Zsh）、指向目录符号链接、尾斜杠路径、运行中途目标变为目录（`os.replace` 拦截）、暂存产出为目录，以及 T692 `run.sh` 端到端（`C_31.json` 为目录时退 4、停派 `C_32`、无 `ALL_DONE`、目录保持为空、无暂存目录残留）。 |
| P1-2 | 1）预留目录扫描改为 `_bench_slot_helper`（`python3` `os.lstat`＋`os.access(R_OK\|X_OK)`＋`os.listdir`）：不再吞掉查槽错误，仅跳过正常退出并发释放的 `FileNotFoundError`；若预留目录无权限（`0300`/`0400`/`0000`）或槽文件不可读、或路径非目录，则返回退出码 10 且不输出计数，`bench_run_godot` 按「满／未知」拒绝放行并重试超限后退 9；启动前亦校验预留目录可读写遍历。2）`bench_acquire_lock` 增写唯一 `${lockdir}/token`，`bench_run_godot` 改由即将 `exec` 为 Godot 的同 PID 子进程（trampoline）在 `exec` 前先原子落盘带真实 `godot_pid=$$` 的预留槽，随后屏障复检 `${lockdir}/token`：若启动锁已被回收易主则自删槽退出 137、绝不 `exec` Godot；通过复检才写 `committed` 并 `exec` Godot，启动器看到 `committed` 后放锁，彻底消除「Godot 已启而槽无 PID」窗口。`bench_reclaim_stale_lock` 回收失效锁时同步清理已确认死亡的残留槽（保留存活孤儿 Godot 槽直至其退出）。 | `测试量数公共.py` 新增 `test_unreadable_slotdir_blocks_spawn_as_full` 与 `test_kill_launcher_before_pid_commit_never_exceeds_4` 全过：1）`chmod 0300` 下 `effective-count` 退 10 无输出，第二场退 9 拒启且峰值 `LIVE ≤ 4`（另覆 `0400`/`0000`）；2）在槽 `mv` 提交前暂停 trampoline 并 `SIGKILL` 持锁内层启动器，第二场回收锁启第 4 个后放行 trampoline，其复检 token 失效自退不启第 5 个（峰值 `LIVE=4`）；提交后立杀启动器且慢 Godot 延迟 1.8s（> `BENCH_LOCK_INIT_GRACE=1`）可见，孤儿槽全程挡住第二场至退出并自动回收（峰值 `LIVE=4 / VIS=4`）。 |

## 已知局限

- 跨车道启动预留依赖各车道共享同一 `BENCH_LOCKDIR`（及 `${BENCH_LOCKDIR}.slots`）；若某任务显式指定不同的 `BENCH_LOCKDIR` 或绕过 `量数公共.sh` 直接启动 Godot，仅能在该进程进入 `pgrep -x Godot` 可见后被计入上限。
- 预留槽目录扫描、严格 JSON 校验与 `os.replace` 原子发布依赖本机 `python3`（缺失时一律保守失败拒启／拒发，不会退化放行）。
- 暂存原子发布面向 macOS／POSIX 本地文件系统（暂存目录建在输出父目录下以保证同文件系统原子 `rename`），不覆盖网络文件系统或非 POSIX 文件系统语义。

## 验证

- 语法检查：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` → `1369 个 .gd，0 个问题`；`/bin/bash -n` 与 `/bin/zsh -n` 检查 `量数公共.sh` 均通过；`git diff --check` 通过
- 发行空壳：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` → `102 个脚本，1087 个函数都有`（退出码 0）
- 公共脚本单测：`python3 -m unittest 03_再刷重制_Godot/07_开发环境/测试量数公共.py -v` → **20/20 全部通过**（27.61s）
- 工具回归：`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` → **25/25 项全部通过**（163s，含 `量数公共脚手架`、`选测替身与 检查.sh 解析`、`交付自检与待合看板`）
- 本机受影响专项（`选测.py main --list`）：`并行测试.py ... xiyou_nanoha_batch xiyou_t538_hp_audit` → `xiyou_nanoha_batch` 99/99、`xiyou_t538_hp_audit` 115/115 全部通过
- 云端选测：没跑云端（本单仅改 `tests/` 与开发工具脚本，未改任何游戏运行代码，已在本机跑齐语法检查、发行空壳、工具回归 25/25、全部受影响专项及 9 项量数实机回归）

## 交接板

- 下一步：若需修 `modes/xiyou/core/alien_battle.gd:1401` 连命词缀 `_shield_loss` 直接扣 `b.shield` 绕过「坚不可摧」原生护盾来源钩子的问题，另开战斗代码卡补 `XTianqiRunewordSigs.on_native_shield_absorbed(b, take, float(b.shield))`（与 `shield_ledger.gd:230-231` 同口径）。
- 用户试玩说明：无（开发工具与测试脚本改进，玩家不可见）
- 需要用户决定：无

## 进度账

- 无

## 可优化（流程／工具／效率）

- 已做：抽出 `03_再刷重制_Godot/07_开发环境/量数公共.sh` 统一承载失效锁回收、`pgrep -x Godot` 上限 4 守卫、失败即退与基线指纹校验，并接入 `测试量数公共.py` 到 `工具回归.py` 与 `检查.sh`（回退方法：还原 `run.sh`/`run_r1.sh`/`run_r2.sh` 并移除两份新增文件与工具回归接线）。
- 建议：后续新开的量数脚本统一 `source 03_再刷重制_Godot/07_开发环境/量数公共.sh`，不再各自手写锁目录和 `ps | grep` 计数。

## 动了的共用函数和开关

无（未改动 `modes/`、`scenes/` 或任何游戏运行代码）。

## 本分支提交

- `b24cb02f0` T725 量数脚本公共化（失效锁回收、pgrep -x Godot ≤4、失败即退、基线指纹）与五处测试脚手架修正
- `e764323ee` T725 交付单入仓（8 项验收实测、alien_battle:1401 核查结论、工具回归 25/25）
- `211f40d53` T725 R1 返修：本次暂存路径＋严格 JSON 校验、跨车道启动预留硬上限 4 与 pgrep 故障处理
- `85ecd8741` T725 交付单补 R1 返修节与 P3-1 路由订正、P2-1 另开卡注明
- `58ad65d1e` T725 R2 返修：目录目标拒绝＋os.replace 原子发布、预留目录无权限拒启与 PID 先落盘防强杀竞态
