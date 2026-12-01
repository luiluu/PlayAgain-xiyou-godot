# 交付：luiluu/t538
- 车道／工作者：C 规则·机制／原 cc（claude-opus-5-5＋high，P8）→ 小A 接手返修（Antigravity Neon＋high，T538，事项 73）→ **cc 接回 R3 返修（claude-opus-5-5＋high，P8，小o 复核 R2 P1-3／P2-4）**
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【小A·T538·未经审查】怪物基建：逐状态逐只四栏记账＋三档试测／50% 线工具＋首领机制免伤候选名单＋核查返修（dev.待定）
- 依据：预算稿 v0.16 七.5～6、配套第四节与附表一·三、D290；v0.16 复核带进本卡的小A P2-23、小o P2-17／P2-23、cc P3-30；以及换家核查报告 `核查_T538_小A.md`（P1×4、P2×5、P3×3 全清）。只改天启篇量数口径：记账只在 `XBattleLogic.end_turn_audit` 为真时跑（虚拟玩家量数开，正常战斗和西游档恒假）。
- 新 `modes/xiyou/core/tianqi_hp_audit.gd`（`XTianqiHpAudit`）：逐只敌人、逐条（招／状态／再生／元素跳伤／敌群事件／回合开始）记**实际掉的血**，分四栏（行动里打的、5% 预算内、预算外、首领回的血）＋诊断栏 other；提供 14 个 `*_of` 静态门面供西游脚本调用，兼容发行空壳且 `发行空壳特例.json` 零新增；再生只记一次净写回（负进预算内、正进首领回血、0 两栏都记 0），正负两侧估值与各源占比（排除逆祷挡掉的负再生源）、封顶夹掉、取整、护盾吸收／击穿减半、1 血夹断、满血溢出、减疗全在 `regen_diag` 拆清；每行带「跟不跟开场血变」标记（拿不准一律待测）和结算时最大生命，元素跳伤挂状态时就存封顶依据（原始每跳、上限、锁值最大生命、是否封顶，`XTianqiElementEffects.dot_record`），`tick_dot` 发生时连同来源交给记账（致死清状态不丢来源，不拿历史最大生命倒推）；每回合逐只对总账；D273 核对「实扣＋预算消耗＋ExtDoT 击杀」全口径；`entries()` 保留逐笔分支序列 `branches` 并用精确序列取代笼统 `"mixed"`。
- `battle_logic.gd` 只加静态门面调用：`var hp_audit = null` 去类型注解，`act`／`_forced_run`／`start_turn`／`_drive_events` 外包一层（`end_turn_audit` 假时直接调原函数体），`end_turn`／`turn_end_battler`（含 `actor` 侧敌源寄生回血归因、ExtDoT 击杀后的 D273 检查）和 `_regenerate`（护盾前中段值记录）只在 `end_turn_audit` 为真时喂记账，`_audit_step` 多三个带默认值的参数。`enemy.gd` 加只读的 `regen_audit_parts()`（含按源拆分的 `pos_rates`/`neg_rates`，`drop != 0` 时排除逆祷挡掉的状态）和量数用的 `XEnemy.measure_hp_mult`（默认 1.0）。`action_sequence.gd`、`ext_dot.gd`、`tianqi_element_effects.gd` 与 `tianqi_qiyin_effects.gd` 仅在 `end_turn_audit` 为真时分别上报行动序列 HP 百分比／条件读血、预算扣减、元素跳伤来源与灰镰／队友追击目标血量依赖。
- 新 `tests/virtual_player/t538_anchor_tools.gd`：三档拆分（校验正血量、三档互异、同分支才配对、拒绝笼统 `"mixed"` 分支、非有限防护）、50% 线 gate（**删掉扣血的 nonneg 口子**，没拆开一律「50% 待判」；回血只证斜率 ≥ 0 就给上沿；非有限待判）、试测血量、三档待测并集评估、短场线性外推、第四档校验与整场级短场／分支不符回退（覆盖空待测列表）、初始锚（只自动采用正／正且有限的解，负／负、0／0、非有限、分子不正、分母不正分开标）。
- T438 脚手架加 `--hp-audit`、`--hp-trial`、`--target-turns=N`（默认或显式目标回合，支持短场外推打 `short` 标、三档待测并集与第四档实测 `open_anchor` 及不符回退），1～30 层读 `XGuardianRework.TROOPS`（只做记账冒烟）。
- 新 `tests/virtual_player/t538_mech_flat_scan.py`：只读扫出「首领机制免伤候选名单」（13 只），没填进 `boss_mech_flat_states`，报 Kyo 定。
- `07_开发环境/选测对照.json` 新增 `virtual_player` 分组（`tests/virtual_player/*` 命中时只选测对应引用场景与回退 `xiyou_t538_hp_audit.tscn`，不再把云端选测打满全仓 866 场景）。
- 新专项 `tests/xiyou_t538_hp_audit.tscn` 115 条（原 67 条＋首轮返修 31 条＋小o 复核再修 10 条＋小o 复核 R2 再修 7 条）。

## 核查返修逐条回应（核查_T538_小A.md）

### P1（4 条，全清）
1. **P1-1（西游发行包开战 Parse Error：空壳缺 `XTianqiHpAudit` 实例方法）**：
   - 改法：`modes/xiyou/battle/battle_logic.gd` 改 `var hp_audit = null`（去类类型注解）、删 `_hp_aud()`，所有调用改为 `XTianqiHpAudit.*_of(...)` 静态门面；`modes/xiyou/core/tianqi_hp_audit.gd` 新增 13 个静态门面方法（`sync_of`、`step_of`、`begin_act_of`、`end_act_of`、`begin_event_of`、`event_runner_logs_of`、`end_event_of`、`note_extdot_budget_of`、`note_target_dep_of`、`note_regen_mid_of`、`regen_pre_of`、`regen_post_of`、`check_d273_dead_of`、`close_turn_of`，含 `if not logic.end_turn_audit: return` 首行守卫，规则 2 自动生成空壳安全返回，`发行空壳特例.json` 零新增）。
   - 验证：`发行空壳.py check` 通过（91 脚本 / 906 函数）；`测试发行空壳.py` 29/29 通过；空壳树 `xiyou_battle` 9/9 通过、两场景均零 `Parse Error`/`SCRIPT ERROR`；`xiyou_t538_hp_audit` `p1_1.*` 通过。
2. **P1-2（`_drive_events` 内强制行动错归 `out_budget|event` 且与 `action` 串账）**：
   - 改法：`battle_logic.gd` 拆 `_forced_run` / `_forced_run_body` 并用 `begin_act_of(self, u, skill, true)` / `end_act_of(self, out)` 包裹强制行动；`_drive_events` / `_drive_events_body` 用 `begin_event_of` / `event_runner_logs_of` / `end_event_of` 分段，事件本体（331/334/336 等）在强制行动前刷进 `event`，强制行动返回的 `views` 不再喂进 `step("event")`。
   - 验证：专项 `p1_2.*` 通过；返修后 9 场冒烟全 9 场 `out_budget|event = 0`（旧版每场 1.5 万～4.2 万）。
3. **P1-3（`_elem_lock` 遇护盾全吸灼烧或 `tick <= 0` 导致寄生错标 `elem:burn` 且 `CONST`）**：
   - 改法：`tianqi_hp_audit.gd` 在 `step()` 的 `elem_from` 分支中，先识别元素 DoT 日志（`type == "regen"`、无 `state`、`hp >= 0`）并在跳过 `loss == 0.0` **之前**递增 `elem_seen[e]`；`_elem_lock` 过滤 `float(dot[k].get("tick", 0.0)) > 0.0`。
   - 验证：专项 `p1_3.*`（灼烧被护盾全吸＋寄生跳伤同回合）通过，寄生准确归 `elem:parasite` 且读到正确 `lock_mhp`。
4. **P1-4（`action_tag` 漏标 `b.hpRate()` 招式如 10125/10020 及灰镰处决等非公式路径）**：
   - 改法：`tianqi_hp_audit.gd` 将公式正则升级为大小写不敏感 `(?i)\b(b|target)\s*\.\s*(hp|mhp|hprate|hp_rate)\b`；检查 `XTianqiSkills.spec(sid)`（含 10125 的 `target_hp_lost` 及 `target_hp_rate` / `target_hp_above` / `target_hp_below` / `target_full_hp` / `mhp_pct`）与 `sk.effects` code 11 `value1 != 0`；`end_act` 合并嵌套行动、动态 `note_target_dep_of`、奇印（非首领 `execute_normal`、`low_hp_target_dmg_pct`、`execute_ramp`、首领 `boss_low_hp_dmg_pct`、队友 `ally_followup_execute`）与二号号角（`XTianqiTrumpet._has_now(logic, user, 2)`）。`tianqi_qiyin_effects.gd` 在 `if logic.end_turn_audit:` 下对灰镰处决与队友追击处决上报 `note_target_dep_of`。
   - 验证：专项 `p1_4.*`（含 10125、10020、灰镰处决、二号号角、嵌套行动）全部标 `PENDING` 通过。

### P2（5 条，全清）
1. **P2-1（`_signed` 把负的 `other` 吞进 `boss_heal`＋22 层 `battler_refresh` 根因未查）**：
   - 改法：`tianqi_hp_audit.gd` `_signed` 当 `col == "other"` 时恒写 `"other"` 不再转嫁 `"boss_heal"`；定位 22 层 `battler_refresh` 根因为 `battle_logic.gd` `turn_end_battler` 仅在 `b is XEnemy` 时记账，当己方 `XActor` 回合末触发敌源寄生 DoT（`_parasite_heal` 给敌人回血）时未认领，漏到敌人 `battler_refresh` 才被兜底。新增 `aud_actor := end_turn_audit and b is XActor` 在 `actor_extdot` / `actor_state_regen` / `actor_state_turn_end` 及时认领敌人血差。
   - 验证：专项 `p2_1.*` 通过；返修后 9 场冒烟 22 层 s1/s2 寄生回血准确归 `boss_heal|elem:parasite_heal`，全 9 场 `battler_refresh = 0`、`other_abs = 0.0`。
2. **P2-2（`regen_diag` 1 血夹断与护盾击穿减半归因＋预算行 `budget_used`＋同侧各状态占比）**：
   - 改法：`enemy.gd` `regen_audit_parts()` 新增按源拆分的 `pos_rates` / `neg_rates`（`"enemy"` / `"state:<id>"`）；`ext_dot.gd` 在 `end_turn_audit and b is XEnemy` 下调用 `note_extdot_budget_of` 记单状态预算消耗；`battle_logic.gd` `_regenerate` 在 `end_turn_audit and b is XEnemy` 下调用 `note_regen_mid_of` 记护盾前 `dh`；`tianqi_hp_audit.gd` 将 `regen_diag` 拆清 `overflow`（1 血夹断）、`shield_absorbed`＋`shield_halved`＝`shield_total`、真实 `reduced` 及 `pos_shares`/`neg_shares`；`step()` 在 `in_budget` 状态行写 `budget_used`（护盾全吸 `loss == 0` 时也记录）。
   - 验证：专项 `p2_2.*` 通过。
3. **P2-3（D273 预算消耗与 ExtDoT 击杀漏检）**：
   - 改法：`tianqi_hp_audit.gd` `_check_d273` 补核 `used <= limit` 与 `used + regen_budget <= limit`（与 `states + max(0, net) <= limit` 并行）；新增 `check_d273_dead_of(self, b)`，在 `battle_logic.gd` `turn_end_battler` 中若 `XExtDot.tick` 直接击杀敌人也照样跑 D273 断言。
   - 验证：专项 `p2_3.*`（护盾全吸超预算、ExtDoT 击杀）通过；9 场冒烟 93/93 次 D273 全过。
4. **P2-4（`--hp-trial` 第四档不符未回退、未用实测 `open_anchor`、目标回合退化、三档漏并集）**：
   - 改法：`t538_anchor_tools.gd` 新增 `extrapolate_entries`、`eval_three_levels`（取三档待测入口并集）、`apply_fourth_level`（校验第四档实测 `open_anchor`、是否短场、分支一致性、是否冒出新待测入口，任一不符将 `gate` 回退为 `50% 待判`、`anchor` 回退 `wait50`）；`t438_d271_benchmark.gd` 新增 `--target-turns=N` 接入上述三步。
   - 验证：专项 `p2_4.*` 通过；9 场 `--target-turns=8` 冒烟中 29/31 层可正常按前 8 回合窗口拆出部分入口（如 29 层 s1 9/12、31 层三档并集显式多出 2 个待测入口），且敏感性锚不再退化为 `h0`。
5. **P2-5（`split()` 重复第三档误放过＋非有限溢出防护）**：
   - 改法：`t538_anchor_tools.gd` `split()` 校验三档 `h > 0`（`non_positive_level`）且两两互异（`same_level`），并对 `alpha`、`beta`、`pred`、`gate.hi/lo`、`anchor` 商 `num/den` 与 `extrap_ok` 全加 `_finite` 守卫。
   - 验证：专项 `p2_5.*` 通过。

### P3（3 条，全清）
1. **P3-1（`CONST_STATE_SCRIPTS` 误填 `[864]` 而漏 18 个叠毒状态）**：替换为源码实查的 18 个 `_stackingPoison` 状态 ID `[106, 460, 484, 488, 498, 502, 504, 505, 506, 547, 548, 550, 551, 687, 703, 732, 831, 894]`，专项 `p3_1.*` 覆盖。
2. **P3-2（`entries()` 注释与 `open_anchor` 含隐藏／援军敌人）**：注释统一为 `turn <= turns`；`_unit` 记 `open_present := (t0 == 0 and not bool(e.hidden))`，`sync` 跳过未出场隐藏敌人，`t438_d271_benchmark.gd` `open_anchor` 仅加 `open_present` 单位，专项 `p3_2.*` 覆盖。
3. **P3-3（改 `tests/virtual_player/*` 触发全仓 866 场景选测）**：`07_开发环境/选测对照.json` 新增 `virtual_player` 分组（`refs: true`, `fallback: ["xiyou_t538_hp_audit.tscn"]`），本次云端选测由 866 降为 533 场景且 `测试选测.py` 全绿。

### 小o 复核再修逐条回应（核查_T538_小A.md「小o 复核」，共 4 条，全清）
1. **P1-3（顶上限寄生／灼烧致死时 `_die` 清空状态导致错标 `elem:dot`／`CONST`）**：
   - 改法：`modes/xiyou/core/tianqi_element_effects.gd` `tick_dot()` 在扣血及 `logic._die(b)` 之前、仅 `logic.end_turn_audit and b is XEnemy` 时调 `XTianqiHpAudit.note_elem_dot_of(logic, b, key, n)` 预先记录元素来源与封顶（`capped`／`mhp_lock`）；`tianqi_hp_audit.gd` 新增 `_elem_dot_q` 队列，在 `step()` 跳过 `loss == 0.0` 前消费队列并优先采用队列记录，若队列与回退均无法识别来源则保守标 `PENDING`（不再默认 `CONST`），`close_turn()` 清空队列。
   - 复现确认：按小o 探针（29 层守层者剩 300 血、500 护盾、灼烧 500＋5% 顶上限寄生）补进专项 `live.p13.shielded_burn_parasite_lethal_follow`，另补灼烧致死两例 `live.p13.burn_lethal_free_const`、`live.p13.burn_lethal_capped_follow`，全部实测通过（`elem:parasite`／`FOLLOW`／`capped`／实扣 300、`recon_bad == 0`）。
2. **P1-4（行动序列按目标最大生命百分比扣血漏标，如曹操 1067 枭雄霸气 `Hp -1%: target`）**：
   - 改法：`modes/xiyou/battle/action_sequence.gd` `_modify()` 在 `boss_pct_immune` 过滤之后、实际执行 `percent and kind == "HP" and t is XEnemy and v != 0.0` 时（且 `logic.end_turn_audit` 为真）调 `XTianqiHpAudit.note_target_dep_of(logic, t, "seq_hp_pct")`；同文件条件判断读取敌人 `hp`/`mhp` 时亦上报 `"seq_cond_hp"`；`tianqi_hp_audit.gd` `end_act()` 对 `_act_dep_targets` 动态依赖无论 `loss` 正负均升格 `PENDING`。
   - 复现确认：按小o 探针（曹操 38 对高血普通敌群施放 1067 枭雄霸气）补进专项 `live.p14.seq_hp_pct_caocao_1067_pending`（整笔含普通命中＋1% 血段标 `PENDING`、`dep_reasons` 含 `seq_hp_pct`）及首领免疫对照 `live.p14.seq_hp_pct_boss_immune_const`（免疫跳过百分比段时保持 `CONST`），全部通过。
3. **P2-2（逆祷挡掉的负再生状态仍参与 `neg_shares` 分摊）**：
   - 改法：`modes/xiyou/core/enemy.gd` `regen_audit_parts(drop := 0.0)` 收集 `states()` 负特性 22-7 时，在 `drop != 0.0` 下照 `XAlienBattle.prayer_regen_block` 同一口径判断 `XImportedBalance.origin(self, sid)` 是否带 `prayer` 词条，命中则排除负再生率（正再生与 `floor_states()` 不受影响）。
   - 复现确认：按小o 探针（普通敌人挂逆祷来源状态 21 −5% ＋普通来源状态 18 −2%）补进专项 `live.p22.prayer_blocked_state_excluded_from_shares`，确认 `neg_shares` 不含 `state:21`、仅含 `state:18` 且占比 1.0、`est == neg_capped_est`。
4. **P2-4（第四档空待测列表短场被放过＋三档／第四档不同分支折成 `"mixed"` 误配）**：
   - 改法：① `tianqi_hp_audit.gd` `entries()` 保留逐笔分支数组 `branches`，同一入口出现多种分支时不再折叠为 `"mixed"`，改记精确逐笔序列 `"seq:" + ",".join(branches)`；② `t538_anchor_tools.gd` 新增 `_is_mixed_branch` 与 `_sample_branch`，`split()` 与 `apply_fourth_level()` 均拒绝笼统 `"mixed"`（返回 `branch_mixed`）并按精确逐笔序列比对分支；③ `apply_fourth_level()` 将第四档短场（`T > 0 and turns4 < T`）与非正血量提升到整场层面判 `whole_ok = false`，即使待测列表为空也退回 `fourth.ok = false`、`fourth.short = true`、`gate.verdict = WAIT50`、`anchor.ok = false`（`kind = "wait50"`）。
   - 复现确认：按小o 探针补进专项 `tools.p24.fourth_short_empty_pending_reverts`、`tools.p24.mixed_branches_rejected_three_levels`、`tools.p24.explicit_mixed_rejected_split`、`tools.p24.fourth_rejects_diff_seq_and_mixed`，全部通过。

### 小o 复核 R2 再修逐条回应（核查_T538_小A.md「小o 复核 R2」，共 2 条，全清；cc 接回返修，claude-opus-5-5＋high）
1. **P1-3（拿历史最大生命倒推挂状态是否封顶，两类跳伤对调）**：
   - 改法：`modes/xiyou/core/tianqi_element_effects.gd` 新 `dot_record(t, raw_tick, src, elem)`，`_try_apply` 挂灼烧／寄生时就存 `tick`（＝min(原始, 上限)，与原来同值，游戏结算不变）、`raw`（未封顶每跳）、`cap`（挂上时 floor(最大生命×5%)）、`mhp_lock`（挂上时最大生命）、`capped`（原始＞上限）、`cap_tie`（原始恰等于上限）；`tick_dot` 把整笔记录交给 `XTianqiHpAudit.note_elem_dot_of`。`tianqi_hp_audit.gd` `_elem_cap_info` 只认这笔依据：`capped`→`FOLLOW`、未封顶→`CONST`、恰等于上限（放大缩小血量分支不同）或缺依据的旧记录→`PENDING`；删掉 `mhp_seen` 与倒推。新字段只在战斗运行时 meta 里，不进存档。
   - 反例进专项（`live.r2p13.*` 4 条）：普通敌人开场最大生命 1,333 先进审计，`measure_hp_mult` 抬到 8 倍（10,664）后走真实 `_try_apply` 挂灼烧，跳前回落 1 倍。例一原始每跳 66＝开场上限、低于挂上时上限 533 → `free／CONST`、`mhp_lock=10,664`；例二原始远超上限被截到 533 → `capped／FOLLOW`、`mhp_lock=10,664`、实扣 533；另 `tie`、`unknown` 两例都 `PENDING`；四例对账都无差。
   - 反证：把审计换回 HEAD 的倒推逻辑实跑，4 条全失败（例一错标 `capped`、例二错标 `free`，与小o 报告一致）。
2. **P2-4（同标签不同触发次数被三档与第四档当可配对）**：
   - 改法：`tests/virtual_player/t538_anchor_tools.gd` `_sample_branch()` 连次数一起比：逐笔全同记「标签×次数」、不同记逐笔序列（自带长度）、只有 `branch`＋`n` 的记「标签×n」；三档 `split()` 与第四档 `apply_fourth_level()` 都经它取标签。
   - 反例进专项（`tools.r2p24.*` 3 条）：三档 3,000／4,000／5,000 每笔扣 500、分别触发 1／2／3 次 → `branch_mismatch`、「50% 待判」、无自动锚（旧版给出 60% 与锚 6,250）；对照三档各两次共线、锚 6,000，第四档两次被接受、一次退回 `branch_mismatch`。
   - 反证：把工具换回 HEAD 版实跑，两条误配断言失败（113/115），对照那条照过。

## 交接板
- 下一步：T450（全层重标）挂本卡的 `--hp-trial --target-turns=N` 跑 1～36 层；动手前先看「没核」第 1、2 条与「要 Kyo 定」第 2 条。
- 用户试玩说明：无（只有量数工具，玩家看不到变化）。
- 需要用户决定：见下「要 Kyo 定」。

## 进度账
- 无（量数基建，不改进度项）。

## 验收（卡上 8 条）
1. ✓ `end_turn_audit` 逐状态／逐只四栏实扣、再生净写回、每回合对账：XTianqiHpAudit；专项 `live.*` + `p1_*` + `p2_*`；返修后 9 场 93 个回合对账 0 处对不上、D273 0/93、`out_budget|event` 0、`battler_refresh` 0、`other` 0。
2. ✓ 三档试测／同分支／四档外推与不符回退／初始锚与 50% 工具：`t538_anchor_tools.gd`＋脚手架 `--hp-trial --target-turns=N`；v0.16 四组例子与返修新增 P2-4/P2-5 断言全进专项。
3. ✓【小A P2-23】删 nonneg：扣血入口没有这个口子了（`tools.a23.deduct_has_no_nonneg_door`）；8 回合 7%×当前血实扣 1,019.49、旧口子 49.49% 漏报、拆开 62.92% 报、锚 3,944.70（`tools.a23.*`）。
4. ✓【小o P2-17】0.14×当前血、先受 2,000：旧单点 47% 漏报，现在待判，拆开 54% 报；真锚落外 2,181.82 对 2,823.53／2,666.67；斜率、样本非有限都待判（`tools.o17.*`、`tools.o2.true_anchor_outside`）。
5. ✓【小o P2-23】`0.15H−40` 8 回合：负／负，正根 1,600 只记不自动采用；0／0、分子无穷、比例 NaN、分子不正、分母不正各一例；试测血量滤掉无穷和负数（`tools.o23.*`、`tools.levels.*`）。
6. ✓【cc P3-30】回血入口只证 β ≥ 0 就给上沿，下沿给不出（`tools.p330.*`）。
7. ✓ 固定减伤跳过开关：**T530 已做**（`XTianqiLedger.NO_ENEMY_FLAT_MIT`）；本卡补断言（`resist.*`）＋候选名单 `../交付截图/luiluu_t538/首领机制免伤候选名单.md`。
8. ✓ 只改天启篇、西游档零改动：记账只在 `end_turn_audit` 为真时跑；`zero.*` 断言通过；发行空壳 `check` 91 脚本 / 906 函数全过、`测试发行空壳.py` 29/29 通过、空壳树 `xiyou_battle` 9/9 通过且零 `Parse Error`/`SCRIPT ERROR`。

## 要 Kyo 定
1. **首领机制免伤名单**（`../交付截图/luiluu_t538/首领机制免伤候选名单.md`）：带固定减伤来源的敌人 554 只，541 只只有行动表「伤害抵抗」被动（已跳过）。机制候选 13 只：木桩Ⅰ～Ⅵ、英雄级木桩 I～IV（敌群事件挂「抵抗 1W／5W／10W／50W」状态）、2022／2023 荒天帝（自己的招「麒麟天护」挂「麒麟之气」，每下 2,500）、1999 铜焰·守誓巨龙（伤害钩子，每 5 回合只有第 4 回合不加 1e11／5e10，开关管不到、照旧生效）。现在除了 1999，这些都被跳过了。要留哪些（填进 `boss_mech_flat_states`），请 Kyo 定。「读血可达」「敌穿」两项没核。
2. 三档试测在真实战斗里，若某档提前打完（短于目标回合）现按口径标 `short` 并按线性外推、与完整档分支不匹配而落「50% 待判」（如 22 层 3 个种子、29 层 s3）；同时真实多回合战斗里因暴击／随机数分叉也会出现 `not_collinear`。T450 全层重标前如需放宽短场外推或共线容差，属于口径决定，本卡按原规矩未放宽。

## 发现（不是本卡的活，报出来）
- **D273 浮点多 1 点**：最大生命 100,000、+3% 和 −5% 相加是 −0.020000000000000004，向下取整成 −2,001（照代码顺序，`battle_logic.gd` `_regenerate`）。带正再生时 D273 只验率，记账工具不报泄漏；改不改归管 D273 的卡。
- **天启篇开场 TP 每遍不同**：钉住 `random_master`、不开记账，同一场连打两遍 TP 也不一样（专项 `zero.tianqi.control_off_eq_off` 先挂了才发现）；血量一样。本卡比对前把 TP 归 0，来源没查。
- **31 层女娲化形回血**：3 个种子每场首领回的血 1,452 万～1,961 万，是开场血的 1.87～2.52 倍，几乎全在敌群事件那一步（key `event`，标待测）。31 层血量表重取时这一路不能按常数算。
- **本机 `xiyou_battle_ui` `action_log_shown` 既有帧率时序问题（与本卡无关）**：在本机 Mac 负载下，`发行空壳.py smoke` 跑 `xiyou_battle_ui` 稳定在 `action_log_shown` 差 1 条（181/182，无任何 `Parse Error`/`SCRIPT ERROR`）。已做对照实验：将 `battle_logic.gd` / `enemy.gd` / `ext_dot.gd` 回退到不含 T538 任何改动的干净基线 `ef322203f`，复现出完全一致的 `FAIL action_log_shown`（181/182）；原因与 T452（`c6a3371e3`）记录相同，T225 下 `target.hp < hp` 发生在物理帧 `started+25`、到 `_finish_action` 清空 `_log_lines` 仅剩 18 个物理帧，而用例等了 20 个 `process_frame`。本次云端 CI（run `46563462723`）中 `xiyou_battle_ui` 已全绿通过；本卡未越界修改 `xiyou_battle_ui.gd`。

## 没核
1. 三档试测在真实战斗里因短场 `short` 或暴击／随机分叉 `not_collinear` 仍有部分入口落待判（如 `--target-turns=8` 下 29 层 s1 拆开 9/12、31 层 s3 拆开 5/9，22 层全短于 8 回合而落 `branch_mismatch`）。工具照规矩记待判，没放宽。
2. 行动一栏的分支标签只有「打死／弹字比实扣大／普通」（加短场外推 `short`），伤害入口里的上限夹、夹到 0、固定免伤扣没扣、血线分支没在 `damage.gd` 里打标；读目标生命的招（含公式、spec、effects、奇印、号角）一律标待测，不细分。
3. 行动一栏按「招 × 目标」一行，同一次行动里的反击、追加、元素效果并在这一招里，没拆到效果。
4. 战斗最后一回合（打完没走 `end_turn`）不对账：冒烟 93 个回合对账是走了 `end_turn` 的回合。
5. 导入角色附加的负再生（×0.01 那一支）没有实战用例，只有诊断列的归类；护盾击穿与 1 血夹断有实战用例。
6. 22、29 层用的是 D271 毕业队（进度标尺 N03 还没做），只证记账，不当数值结论。
7. 名单里「读血可达」「敌穿」没核；扫描只认行动表、敌人自己的招挂状态、敌群事件 333，别人给它挂的状态没扫。

## 可优化（流程／工具／效率）
- 已在本卡完成：`07_开发环境/选测对照.json` 补 `virtual_player` 分组，改 `tests/virtual_player/*` 不再触发全仓 866 场景选测（本次降为 533 场景）。
- 建议：T450 跑全层前先定「短场外推与真实随机分叉怎么配」的口径（见要 Kyo 定第 2 条），归 T450。

## 动了的共用函数和开关
| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic.act` | 372 处（`git grep -nE '\.act\(' -- '*.gd'`，另有 battle_logic.gd 内 3 处） | 调用方 375 处逐处结论：签名、返回值不变；`end_turn_audit` 假时第一句就 `return _act_body(...)`，和原来同一个函数体；没有子类覆写 `act`。嵌套的 act 走同一外包，记账按深度只在最外层记且合并嵌套 `target_dep` |
| `XBattleLogic._forced_run` | 8 处（`git grep -n '_forced_run(' -- '*.gd'`，含 2 处测试子类覆写与 5 处调用） | 调用方与覆写逐处结论：签名、返回值不变；`end_turn_audit` 假时直接 `return _forced_run_body(...)`；审计开时通过静态门面 `begin_act_of`/`end_act_of` 归入 `action` 栏，子类覆写逻辑不受影响 |
| `XBattleLogic.start_turn`／`_drive_events` | start_turn 由各宿主调；`_drive_events` 2 处（troop_events、resume_event） | 审计关时直接调原函数体；审计开时 `_drive_events` 通过 `begin_event_of`/`event_runner_logs_of`/`end_event_of` 分段，不再把强制行动 `views` 混入 `event` |
| `XBattleLogic._audit_step` | 25 处（`git grep -n '_audit_step(' -- '*.gd'`） | 新加的三个参数都有默认值，旧调用不变；它本来就只在 `aud` 为真时调；`end_turn_sources`／`end_turn_states`（baseline_dps 读）照旧 |
| `XBattleLogic.turn_end_battler`／`end_turn`／`_regenerate` | `_regenerate` 20 处（`git grep -n '_regenerate(' -- '*.gd'`）；其余各 1 处 | 只在 `end_turn_audit` 为真的分支里加静态门面调用；西游档和正常战斗 `end_turn_audit` 恒假，零路径变化 |
| `XExtDot.tick` | 10 处（`git grep -n 'XExtDot\.tick(' -- '*.gd'`） | 仅在 `logic.end_turn_audit and b is XEnemy` 时调 `XTianqiHpAudit.note_extdot_budget_of` 记录预算消耗，不改变伤害与状态结算 |
| `XActionSequence._modify`／条件读取 | `action_sequence.gd` 内部（行动序列执行器） | 仅在 `logic.end_turn_audit` 为真、实际执行敌方 `HP` 百分比修改或条件读取敌人 `hp`/`mhp` 时调静态门面 `XTianqiHpAudit.note_target_dep_of`；审计关或西游发行包零路径变化 |
| `XTianqiElementEffects.tick_dot` | 3 处（`git grep -n 'tick_dot(' -- '*.gd'`） | 仅在 `logic.end_turn_audit and b is XEnemy` 时、致死清状态前调 `XTianqiHpAudit.note_elem_dot_of` 记录来源与封顶，不改变伤害与状态结算 |
| `XTianqiQiyinEffects`（灰镰处决／队友追击处决） | 天启篇奇印内部钩子 | 仅在 `logic.end_turn_audit` 为真时上报 `XTianqiHpAudit.note_target_dep_of`，不改变奇印伤害逻辑 |
| `XEnemy.param(0)`＋`XEnemy.measure_hp_mult` | 32 处 `param(0)`（`git grep -nE 'param\(0\)' -- '*.gd'`） | `measure_hp_mult == 1.0` 时返回值和原来完全一样（先判等再乘）；只有 t438 脚手架试测时改，跑完改回 1.0 |
| `XEnemy.regen_audit_parts`（新） | 1 处（`tianqi_hp_audit.gd`） | 只读，调 `regen_rates`／`cap_neg_hrg`，`drop != 0` 时照 `XAlienBattle.prayer_regen_block` 排除逆祷挡掉的负再生源，不改状态 |
| `07_开发环境/选测对照.json` | 选测映射表 | 新增 `virtual_player` 组（`tests/virtual_player/*`），`测试选测.py` 全绿；`发行空壳特例.json` 相对 `main` 零改动 |

## 数值报告：逐种子分布（返修后复跑）
量数口径：模板 C（炼狱 2 超 2 强、D271 毕业装）、1 队、war 线、种子 1～3、`--hp-trial --target-turns=8`（R3 返修后 12-01 在 `d5cc96bcd` 上整 9 场重跑，1,157 秒；与 R2 版逐场比对只有 31 层种子 3 一个入口改判，其余逐项相同；这 9 场里没有敌人身上的元素跳伤行，P1-3 改动在冒烟里无可见差别）；剔除：没有（9 场都胜，没有事件中止场，全部计入）。逐场表见 `../交付截图/luiluu_t538/smoke_逐种子.md`，原始数据 `smoke_22_29_31.json`、日志 `smoke.log`。

| 层 | 种子 | 结果 | 回合 | 对账（不对的／回合） | D273（不过的／次） | `out_budget\|event` | `battler_refresh` | other | 三档后（`--target-turns=8`） |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 22 | 1 | 胜 | 6 | 0/5 | 0/5 | 0 | 0 | 0 | 待判（三档 6/9/6，`short` 分支不匹配；寄生回血归 `elem:parasite_heal`） |
| 22 | 2 | 胜 | 7 | 0/6 | 0/6 | 0 | 0 | 0 | 待判（三档 7/8/6，`short` 分支不匹配；寄生回血归 `elem:parasite_heal`） |
| 22 | 3 | 胜 | 7 | 0/6 | 0/6 | 0 | 0 | 0 | 待判（三档 7/9/7，`short` 分支不匹配） |
| 29 | 1 | 胜 | 14 | 0/13 | 0/13 | 0 | 0 | 0 | 待判（前 8 回合拆开 9/12，余 3 `not_collinear`） |
| 29 | 2 | 胜 | 12 | 0/11 | 0/11 | 0 | 0 | 0 | 待判（前 8 回合拆开 8/11，余 3 `not_collinear`） |
| 29 | 3 | 胜 | 8 | 0/7 | 0/7 | 0 | 0 | 0 | 待判（三档 8/7/8，`short` 分支不匹配） |
| 31 | 1 | 胜 | 14 | 0/13 | 0/13 | 0 | 0 | 0 | 待判（三档并集 11 入口，拆开 3/11） |
| 31 | 2 | 胜 | 16 | 0/15 | 0/15 | 0 | 0 | 0 | 待判（三档并集 12 入口，拆开 4/12） |
| 31 | 3 | 胜 | 13 | 0/12 | 0/12 | 0 | 0 | 0 | 待判（三档并集 9 入口，拆开 5/9；R3 起 `skill:5710` 三档触发 7/7/6 次改判分支不符） |

统计量：回合中位数 22 层 7（6～7）、29 层 12（8～14）、31 层 14（13～16）；胜率 9/9；对账总计 0/93、D273 总计 0/93、`out_budget|event` 0、`battler_refresh` 0、`other` 0。

## 验证
- **R3 返修（小o 复核 R2，cc，代码提交 `d5cc96bcd`）**：
  - `xiyou_t538_hp_audit` **115/115**（本机隔离 `HOME`、`--audio-driver Dummy`）；新 7 条反证：审计换回 HEAD 倒推逻辑 111/115（`live.r2p13.*` 4 条失败），工具换回 HEAD 版 113/115（`tools.r2p24.count_mismatch_three_levels`、`tools.r2p24.fourth_count_mismatch_reverts` 失败），反证后文件已复原。
  - 本机并行 8 场全过：`xiyou_tianqi_element_effects`、`xiyou_guardian_burn_regen`、`xiyou_battle`、`xiyou_battle_events`、`xiyou_t530_ledger_core`、`xiyou_tianqi_extdot_cap`、`xiyou_regen_popup`、`xiyou_entry_release`；`语法检查.py` 0 问题（1300 `.gd`）；`发行空壳.py check` 通过（91 脚本／907 函数）。
  - `检查.sh --affected main --cloud` 前台跑完**退出码 0**（选测 533 场景，车道沿用 10 个；云端相对上次通过的 `8bdaecc5a` 增量 8 场景 2 片全过，`gh run watch 46754637654` 结论 success）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46754637654 ；本地文档登记、守卫、工具回归、内容覆盖、事件空绿全部通过。
  - 记账冒烟 9 场在 `d5cc96bcd` 上整轮重跑（见「数值报告」）。
- **专项回归**：`xiyou_t538_hp_audit` **108/108** 通过（本机隔离 `HOME`，零 `SCRIPT ERROR`）；提交 `ac5796df0` 上相关 15 场景本机并行全绿（0 偶发）：`xiyou_t538_hp_audit`（108/108）、`xiyou_action_sequence`（117/117）、`xiyou_boss_sequence`（8315/8315）、`xiyou_alien_affix`（2184/2184）、`xiyou_battle`（9/9）、`xiyou_battle_events`（108/108）、`xiyou_entry_release`（18/18）、`xiyou_guardian_burn_regen`（48/48）、`xiyou_regen_popup`（28/28）、`xiyou_save_cold_load`（27/27）、`xiyou_t530_ledger_core`（59/59）、`xiyou_tianqi_element_effects`（101/101）、`xiyou_tianqi_extdot_cap`（23/23）、`xiyou_tianqi_qiyin_effects`（71/71）、`xiyou_tianqi_save`（82/82）。
- **语法与工具检查**：`语法检查.py` 0 问题（1300 `.gd`）；`工具回归.py` **24/24** 全通过；`测试发行空壳.py` **29/29** 全通过（`DIRECT_RC=0`）；`发行空壳.py check` 通过（91 脚本 / 907 函数，生成 `XTianqiHpAudit` 全部 14 个静态方法）。
- **发行空壳开战冒烟**：隔离目录＋独立 `HOME` 实跑 `发行空壳.py tree`＋`发行空壳.py smoke` **退出码 0 通过**（`空壳树开战冒烟通过：xiyou_battle、xiyou_battle_ui`，双场景零 `Parse Error`、零 `SCRIPT ERROR`）。
- **`检查.sh --affected main --cloud`**：提交 `ac5796df0` 前台完整跑完 **退出码 0**（`选测全部通过`）：
  - 云端选测（基准 `22269d732f`，相对已通过的 533 场景 `c79c5ef1a` 增量跑 419 场景）：**419/419 全绿**（16 片，最长一片 13.9 分钟，0 失败、0 偶发），运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46582058464（首轮 `c79c5ef1a` 533/533 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46563462723）。
  - 本地文档与登记、全部守卫、发行空壳、工具回归、内容覆盖、事件空绿全部通过。
- **记账冒烟**：首轮返修后 22/29/31 层 × 种子 1～3 `--hp-trial --target-turns=8` 9/9 胜、对账 0/93、D273 0/93、`out_budget|event = 0`、`battler_refresh = 0`、`other = 0`；二次返修后复跑 22 层 s1 `--hp-trial --target-turns=8` 确认 `won=True`、`turns=6`、`recon=0/5`、`d273=0/5`、`other_abs=0.0`、`out_budget=0.0`，且 `branches` 字段正常落盘。

## 本分支提交
- `55ff7b596` 逐状态逐只四栏记账＋battle_logic 记账钩子
- `91f2b2d1b` 初始锚／三档试测／50% 线工具＋专项
- `408f7255d` 首领机制免伤候选名单扫描
- `73841ac42` T438 脚手架 --hp-audit／--hp-trial
- `cd7d030b6` 敌群事件、回合开始各记一步
- `446bebe0e` 交付单＋冒烟逐种子数据＋名单 JSON 瘦身
- `f06d72a7e` 交付单：云端选测整轮通过、可合并；补两个 .uid
- `9d4d203ff` T538 返修（小A 接手）：逐条修小A 核查 P1×4、P2×5、P3×3，专项 98/98
- `ac5796df0` 二次返修（小o 复核 P1-3/P1-4/P2-2/P2-4）
- `d5cc96bcd` 三次返修（小o 复核 R2 P1-3/P2-4）：挂状态时存封顶依据、分支配对比触发次数，专项 115/115
- `c79c5ef1a` 合并 `main`（解决 `发行空壳特例.json` 追加冲突）
- `22269d732` T538 返修收尾：删空壳特例冗余条目、更新返修后冒烟数据与交付单逐条回应
- `ac5796df0` T538 二次返修（小o 复核 P1-3/P1-4/P2-2/P2-4）：元素致死留源、行动序列百分比上报、逆祷排除分摊、第四档整场短场与禁 mixed 误配（专项 108/108，云端选测 419/419 全绿）
- （本提交）交付单补全小o 复核 4 项逐条回应与二次返修全绿验证记录
