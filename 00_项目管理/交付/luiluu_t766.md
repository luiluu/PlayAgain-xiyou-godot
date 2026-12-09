# 交付：luiluu/t766

- 车道／工作者：T766 李逍遥多段攻击卡顿（R3 返修）／小A（Neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T766：李逍遥多段攻击合批／免快照／弹字限量 96／精简演出及天启专武普攻修复（含 R1/R2/R3 返修）（dev.待定）

- **排查与定位**：先核实李逍遥（Actor 165）全部多段技能段数并四维分解卡顿：
  - 西游档 `9926 万剑归宗`（`scope=2` 敌方全体，必中物理）：`yepSeq` 为 `whole` 1 段 ＋ `target` 10 段共 11 段/次（`target` 含 `Animation 1035` 与 10 处 `wait` 合计 156 帧）；专武 `78 戮仙剑`/`92 天外天·轩辕剑` 带 `<Replace Attack: 9926>` 且被动 `9930 人剑合一` 开战挂 `State 2564`（`attack_times_add +3`），裸装装专武即 `times=4`（每敌 44 段、8 敌 352 段），叠连击可达 `times=8～20+`（每敌 88～220 段、8 敌 704～1,760 段）。
  - 天启篇：`10751 御剑术` 1 段、`10752 酒神咒` 3 段、`10753 万剑归宗·三段`（专武 78/92 设计普攻，全体 3 段/次，`times=2` 8 敌 48 段，序列保留 156 帧等待）、`9926 万剑归宗`（非普攻，全体 10 段/次，`times=1` 8 敌 80 段）。同时查出天启篇真 Bug：`actor.gd` `replace_attack_objects()` 读了未过 `XTianqiSkills.gear_view()` 的 `equip_list()`，导致天启篇装 78/92 时普攻仍为 10 段 `9926`（×2＝8 敌 160 段），未切换为 3 段 `10753`（同步修复白晶晶穿肠 `1620/1622/1690` 的 `<Replace Attack: 10720>`）。
  - 四维卡顿根因：① **动画与序列等待（占 97% 墙钟耗时）**：`target` 阶段对 `all_targets`（`8×times`＝32～160 项）逐项重播 32～160 次 `Animation 1035` ＋ 156 帧 `wait` ＋ 每段 7 帧 `_push_results` 空日志等待，裸装专武 `times=4` 单次出招耗时 `5,075 帧 = 84.62 秒`（4 倍速仍 `54.70 秒`）；② **逻辑结算**：单段 `_invoke` `4.74 ms`（西游档）/ `10.25 ms`（天启篇），其中 `_damage_value`（`XModuleRegistry.dispatch` 反复深拷贝冻结）占 65%、`views([e, a])` 占 13.5%、`gain`＋快照＋钩子占 21.5%，`times=4～20` 纯逻辑 `1.83～8.12 秒`；③ **快照**：单次 `snapshot` `12.7 µs` 叠加 `effectJournal.duplicate(true)`；④ **弹字**：提速后单敌 132～220 段（叠加轮回 1460/1461 附伤可达 660 段）按 1 帧 1 弹将拖尾 3～11 秒。
- **修改（照 T730 奈叶思路 / D319，全开关独立可回退，见 `O-待定-1`、`O-待定-2`）**：
  - 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xiaoyao.gd`（`XXiaoyao`）四项独立开关（默认全 `true`）：
    1. `BATCH_HITS`（合批）：西游档李逍遥 `9926` 守卫全过时，同目标连续多段复用 `XDamage` 预备帧并按 `(roll∈0..9, crit)` 懒查表，严格按原序消费 8 次随机流抽取（`reflection/counter/hit/evade/critical/formula/variance_a/variance_b`），逐段浮点模拟减血、`record_hp` 累加与受伤充 TP，合并为 1 次 `gain`，跨 `whole`/`target` 复用查表缓存；涉及狂妄／首领分段、吸血、原生护盾、护盾账本、异化包装、受伤解状态、免疫/死斗/自动复活等守卫时自动退回逐段，实际伤害与击杀判定按位零改动。
    2. `LIGHT_EXTRA`（免快照）：西游档 `9926` 合批扣血与逐段兜底期间开启 `XResourceContext.light = true` 免拍 `before/after` 详细快照并跳过 `effectJournal.duplicate(true)`；逐段兜底始终保留每段当场实时 `logic.mark_views(got)`。
    3. `POPUP_CAP`（弹字上限 96，D319）：西游档 `9926` 单次行动每目标最多显示 96 个 HP 伤害数字（保留暴击样式，与轮回 1460/1461、`started_popups`、`user_popups` 共用同一 96 上限），超出段数照常结算不弹字。
    4. `COMPACT_SEQ`（精简全体演出＋分片停点＋西游紧凑分片反击拆段）：李逍遥全体剑招（西游档 `9926`、天启篇 `9926`/`10753`）将 `target` 阶段逐目标重播的剑雨合并为 1 轮全体剑雨动画，并按分片停点（西游档每 4 敌、天启篇每 3 段，停点间 `WAIT 1`）摊平单帧耗时；仅对单一无状态变化且非反击/反射的普通中间主攻段标 `compact_hit` 跳过 7 帧空日志等待，并保留每条作用指令后的公共事件检查点；西游档李逍遥紧凑分片的 `ACTION EFFECT` 标 `split_reactions`，由 `XSequencePlayer` 在同分片 ≥ 2 次反击/反射时分段播放（受 `COMPACT_SEQ` 管控；非李逍遥技能与天启篇不拆段）；结算顺序、目标顺序、随机流与伤害击杀完全不变。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/damage.gd`：`XDamage._calculate` 复用已并入 `main` 的 T780 `_batch_report`/`_capture_report` 预备帧接口（合入 `github/main` `bb96f8216` 后本分支对 `damage.gd` 与 `main` 零差异）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/actor.gd`：新增 `XActor.REPLACE_ATTACK_TIANQI_VIEW := true`，天启篇（`XTianqiSkills.cards_on()`）下 `replace_attack_objects()` 过 `XTianqiSkills.gear_view(e)`，修通专武 78/92→`10753` 与白晶晶 1620/1622/1690→`10720`；西游档零改动。
  - 接线文件：`modes/xiyou/battle/action_sequence.gd`、`battle_logic.gd`、`battle_scene.gd`、`combo_counter.gd`、`sequence_player.gd`。
- **R1 返修（针对小o 核查报告全部 7 项逐条修复）**：
  - **P1 狂妄首领分段**：`XXiaoyao._can_batch` 新增狂妄／首领分段守卫——当 `XHubris._running` 且（攻方穿戴狂妄/无我、目标已有狂妄贡献、目标曾结算复活 `_counted.has(t)`、或目标为权重 ≥ 5 的首领）时退回逐段结算，保证每成首领生命分段盛名（`42`）、分段记录（`[9,9,9]`）、扬名刷新与组内后续段物攻变化、总伤害与击杀账与原版按位一致；同步覆盖队友穿狂妄先建贡献的场景。
  - **P2-1 公共事件检查点**：新增 `_target_ce_yields(seq, list)` 分析原 `target` 序列每条 `ACTION EFFECT` 后是否存在会触发 `_yields_checkpoint` 的指令；`whole` 阶段在整条 `ACTION EFFECT` 全部目标打完后同步一次预约（同原序列），`target` 阶段在每条作用指令后即时调用 `seq._sync_state_reserves()`，一旦产生预约且原序列后续存在 yielding 指令则立刻在当段后执行 `seq._checkpoint()`（无预约时零额外开销），中断检查与 `seq_resume`＋`ACTION EFFECT` 续段与原序列与流式结算完全对齐；`_xiaoyao_act` 改为压栈管理，避免检查点内嵌套 339 强制行动覆盖外层行动状态。
  - **P2-2 逐段实时快照与反击日志**：逐段兜底与合批回退统一走 `_run_step_hits`，每段 `logic._invoke` 后当场调用 `logic.mark_views(got)` 抓实时快照（不再延后到组末统一采样，开关 `LIGHT_EXTRA` 下中间段均有逐段实时 `views`）；新增 `_can_compact_hit` 严格限定仅「单一普通主攻命中、无反击/反射、无状态增减与倒下、非检查点前、非目标末段」才标 `compact_hit`，并在 `sequence_player.gd` 增加双保险守卫（`not has_status and not counter_next and not after_hit_counter`），确保反击命中与状态变化日志完整保留 `_push_results` 与外层基线配对。
  - **P3-1 吸血守卫按标签与系数排除**：新增 `_has_life_steal(skill)` 检查 `skill.lifeSteal` 的 `allNull`/`hpNull`/`hitType` 与 `hpRate > 0.0 or hpFlat > 0.0`，取代固定 100 伤害样本，0.1% 等任意小系数吸血均可靠退回逐段。
  - **P3-2 四开关完全独立与完整回退**：
    1. `action_sequence.gd:_action_effect` 接入 `XXiaoyao.run_action_effect`，关闭 `COMPACT_SEQ` 时仍独立保持 `BATCH_HITS`（`whole` 同目标合批）、`LIGHT_EXTRA` 与 `POPUP_CAP` 各自生效，且四开关全关时直接早返走原版代码；
    2. 仅关 `LIGHT_EXTRA` 时，合批日志 `effectJournal` 改为 `[] if LIGHT_EXTRA else ctx.journal.duplicate(true)`，恢复完整 `before`/`after` 快照记录；
    3. `battle_scene.gd:2931` 受伤动作判据改为 `float(shown.hp) > 0.0 or (XXiaoyao.BATCH_HITS and bool(l.get("batched_damaged", false)))`，仅在合批日志显式标记 `batched_damaged` 且开关开启时生效，不再触碰智识附伤等既有的 `combo_hp` 字段。
  - **P3-3 `started_popups` 与 `user_popups` 计入 96 上限**：`_apply_popup_cap_to_hit` 按 `battle_scene.gd:_hit_visual` 实际渲染顺序（`started_popups` 前段 → `extra` → `extra_popups` → 主击 → `started_popups` 后段，以及无论是否命中的 `user_popups`）统一扣减 96 预算，超额 HP 行复制后置 `hpAffected = false`（保留 MP/TP/状态行）。
  - **P3-4 NaN 回退还原随机流与弹字额度**：`_resolve_batched` 在每段抽数前记录 `XRandomStream` 的 `_rng.state`/`draws`/`journal.size()`/`error`，遇到 `NAN` 时立即回滚随机流状态，并在循环尾退还未实际使用的弹字额度（`_refund_popup_budget`）；若第 0 段即异常则不产生空合批日志，整组交回 `_run_step_hits` 无损逐段重试。
- **R2 返修（针对小o R1 复核报告两项 P2 逐条修复，并合入含 T780 的 `github/main` `bb96f8216`）**：
  - **P2-1 公共事件改动目标后合批用旧伤害**：新增 `XXiaoyao.invalidate_damage_cache(logic)` 遍历清空当前及全部外层 `_xiaoyao_act` 帧的 `dmg_cache`，并在 `action_sequence.gd:_checkpoint()` 中记录 `had_reserved := XBattleCommonEvent.direct_reserved(logic) > 0`，只要真正跑过公共事件（`had_reserved or not ev.is_empty()`，哪怕静默事件无任何可播放记录 `ev == []`）即在 `ev.is_empty()` 早返前立即作废外层整次行动的伤害查表；同步在 `XXiaoyao._cache_sig()` 中补充 `t.enemy_id` 作为纵深兜底。
  - **P2-2 同一分片多次反击画面互相覆盖**：在 `sequence_player.gd` 新增 `_pending_results` 队列与 `_split_before_next_reaction`／`_play_results_chunk`，当单条 `ACTION EFFECT` 结算记录含 ≥ 2 次 `counter`/`reflect` 时，在第二次反击／反射组前（`after_hit` 反击连同前一条触发它的主击 `hit` 一并切出，保持外层 `pushBaseLine`/`popBaseLine` 成对）拆段暂存并交还播放循环；等前一次反击播报横幅、`MESSAGE_SPEED`、反击攻击动画等待与日志方法队列全部结束后再于后续帧播放下一段反击（0 或 1 次反击时 100% 走原路径，零帧差）。
  - **合入 `github/main`（dev.1070，含 T780）**：`damage.gd` 全量沿用 T780 超集实现（已内置 `_batch_report`/`_capture_report`）；`sequence_player.gd` 合并保留 T766 更严格的 `compact_hit` 守卫（兼容 T766 与 T780）及 R2 多次反击拆段；`action_sequence.gd` 并存 `XXiaoyao.compact_active` 与 `XRimuru.compact_seq_active`；合并后重跑 `xiyou_xiaoyao_batch`（177/177）、`xiyou_rimuru_perf`（68/68）、`xiyou_sequence_visual`（73/73）全部通过。
- **R3 返修（针对 cc R2 复核报告 P2、P3-1、P3-3，P3-2 不动）**：
  - **P2 反击拆段限定作用域并纳入 `COMPACT_SEQ` 回退开关**：仅在西游档李逍遥紧凑分片（`xiaoyao.gd` `_emit_chunked_effects` 西游分支与 `_run_mid_checkpoint` 西游分支）为 `ACTION EFFECT` 打上 `split_reactions = true` 标记，`sequence_player.gd` 的 `"ACTION EFFECT"` 分支改为仅在 `XXiaoyao.COMPACT_SEQ and bool(e.get("split_reactions", false))` 时才走 `_play_results_chunk`，其余所有技能与天启篇 100% 回到拆段前行为；补逐帧断言（1 号角色 `160 万剑诀`、Troop 2 两敌满反击，4 倍速 `speed=1` 与默认速 `speed=4` 下两次反击动画均同一帧开始，另验天启篇 `10753` 不标 `split_reactions`、关 `COMPACT_SEQ` 不拆段）。
  - **P3-1 `after_hit` 反击拆段基线配对断言**：在 `xiyou_xiaoyao_batch.gd` 新增 `_BaseLineCountingPlayer` 断言真实 `after_hit` 反击拆段前后 `pushBaseLine` 与 `popBaseLine` 数量完全相等、零基线栈下溢、结束时 `base_lines` 归空；`反向验证.py` 把 `return i - 1` 改为 `return i` 与去掉拆段作用域守卫两项均**咬住了**。
  - **P3-3 开关全关回退口径更正**：反击拆段已纳入 `XXiaoyao.COMPACT_SEQ` 且仅限西游档李逍遥紧凑分片，四开关全关时（含反击拆段在内）确已 100% 回到原行为，同步更新本交付单说明。
- **实测收益（8 敌大敌群 Troop 357，R3 返修后复测确认收益未丢）**：
  - 西游档 `9926` 裸装戮仙剑 `times=4`（352 段）：逻辑 `1,829.4 ms → 122.0 ms`（**15.0×**），画面默认速 `84.62 s → 2.89 s`（**29.3×**），4 倍速 `54.70 s → 2.72 s`（**20.1×**），最大帧间隔 `186.4 ms → 50.1 ms`（>100ms 帧 `1 → 0`）；`times=20`（1,760 段）逻辑 `8,122.1 ms → 141.1 ms`（**57.6×**）。
  - 天启篇 `10753` 专武普攻 `times=2`（48 段，修前错打 160 段 `9926`）：逻辑 `468.5 ms`，画面 `41.11 s → 3.21 s`（**12.8×**），最大帧间隔 `171.5 ms → 51.8 ms`（>100ms 帧 `2 → 0`）；天启 `9926` 主动 `times=1`（80 段）：逻辑 `808.7 ms`，画面 `~21 s → 3.36 s`，最大帧间隔 `50.0 ms`。
- **测试与验证（R3 返修后 `并行测试.py --jobs 2`）**：对照专项 `tests/xiyou_xiaoyao_batch.tscn` **183 / 183 通过**（含 R2 177 项＋R3 新增 6 项）；反向验证 `反向验证.py` 两项（P3-1 `return i - 1 -> return i`、P2 去掉作用域与开关守卫）均**咬住了**；关联专项 `xiyou_nanoha` 311/311、`xiyou_nanoha_batch` 99/99、`t730_nanoha_lag` 1/1、`xiyou_rimuru_rework` 945/945、`xiyou_rimuru_perf` 68/68、`t780_rimuru_lag` 1/1、`t766_xiaoyao_lag` 1/1 全部通过；语法检查 0 问题（1,393 个 `.gd`）、发行空壳 check 0（102 脚本 1,087 函数齐备）、回退开关覆盖 0 新增缺口。
- 玩家可见：优化李逍遥多段剑招在战斗中的演出与结算流畅度并限制单目标单次弹字上限，解决高连击时明显卡顿的问题，实际伤害与击杀判定保持不变。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定-1 | `modes/xiyou/core/xiaoyao.gd` `XXiaoyao.BATCH_HITS`／`LIGHT_EXTRA`／`POPUP_CAP`／`COMPACT_SEQ` | 李逍遥 `9926`（及天启 `10753`/`9926`）多段全体攻击对 `8×times` 逐目标重播动画与 156 帧等待、每段逐次走完整伤害分派并拍快照弹字，裸装专武单招卡顿 84.6 秒、高连击纯逻辑超 8 秒 | 西游档 `9926` 守卫全过时同目标多段合批（按位保真伤害、随机流、TP 与击杀）、扣血免拍详细快照、每目标单次行动弹字上限 96（含轮回附伤、`started_popups`、`user_popups` 共占，照 D319）；李逍遥全体剑招合并为 1 轮剑雨演出并分片停点摊平单帧耗时、仅跳过无状态变化普通中间主击的 7 帧空日志等待且保留每段实时快照与公共事件检查点；西游档李逍遥紧凑分片标 `split_reactions`，同分片多次反击/反射由 `XSequencePlayer` 分段播放（受 `COMPACT_SEQ` 管控，其余技能与天启篇不拆段） | Kyo 12-09 反馈「李逍遥的攻击段数太多了也卡」，照 T730（D319）思路消除卡顿且实际伤害与击杀零改动（T766） | 单关 `XXiaoyao.BATCH_HITS = false`（回逐段）、`XXiaoyao.LIGHT_EXTRA = false`（回详细快照与 `effectJournal`）、`XXiaoyao.POPUP_CAP = false`（回全弹）、`XXiaoyao.COMPACT_SEQ = false`（回原序列并同时关闭西游档紧凑分片反击拆段），四者独立，全关 100% 回到原行为 | 小A（T766） | 保留 |
| O-待定-2 | `modes/xiyou/core/actor.gd` `XActor.REPLACE_ATTACK_TIANQI_VIEW` | 天启篇 `replace_attack_objects()` 读原始 `equip_list()` 未经 `XTianqiSkills.gear_view()` 覆盖，导致戮仙剑(78)/轩辕剑(92) `<Replace Attack: 10753>` 与白晶晶穿肠(1620/1622/1690) `<Replace Attack: 10720>` 未生效，李逍遥天启普攻误打 10 段 `9926` | 天启篇（`XTianqiSkills.cards_on()`）下 `replace_attack_objects()` 改读 `XTianqiSkills.gear_view(e)`，使覆盖表中的 `<Replace Attack>` 正确生效；西游档零改动 | T766 同步排查天启篇李逍遥时查出该缺口，修正后专武普攻正确走 3 段 `10753` | `XActor.REPLACE_ATTACK_TIANQI_VIEW = false` | 小A（T766） | 保留 |

## 交接板

- 下一步：交 cc 复核 R3（核 P2 反击拆段限定西游档李逍遥紧凑分片＋纳入 `COMPACT_SEQ` 开关＋160 万剑诀逐帧同帧断言、P3-1 `after_hit` 基线配对断言及反向验证咬住、P3-3 交付单开关回退口径更正、R3 复测耗时对照），复核通过后交总装合批并入 0.05.02。
- 用户试玩说明：李逍遥带戮仙剑／轩辕剑或多段连击施放万剑归宗时不再长时间卡顿，单目标单次行动最多显示 96 个伤害数字，实际伤害与击杀判定完全不变。
- 需要用户决定：无（照 T730 / D319 既定方案与默认接受的优化口径实现）。

## 进度账

- 无（战斗表现修复与缺陷修正，不改动主表／扩展账完成度口径）。

## 可优化（流程／工具／效率）

- 建议：本次排查发现西游档其他高 `attack_times_add` 叠加 `yepSeq` `target` 段多 `wait`＋全体动画的技能也可能触发同类 `all_targets` 逐目标重播放大效应；后续若再出现同类角色卡顿，可考虑在 `XActionSequence` 把 `XXiaoyao` 的「全体 `target` 动画合并＋分片停点」抽象为通用标记，由战斗专项车道评估。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDamage._calculate` | 0 处分叉（已合入 `github/main` `bb96f8216` 含 T780） | T780 已将 `_batch_report`/`_capture_report` 预备帧接口并入 `main` 且完全兼容 T766；合入 `main` 后本分支对 `damage.gd` 零改动。 |
| `XActor.replace_attack_objects` / `XActor.REPLACE_ATTACK_TIANQI_VIEW` | 7 处（`git grep -nE '[^[:alnum:]_]replace_attack_objects[[:space:]]*\(' -- '*.gd'`） | ①② `battler.gd:762,764`（基类与 `_attack_skill_id_now`）、③ `actor.gd:1358`（本次修改）、④ `enemy.gd:445`（敌方覆写）、⑤⑥⑦ 其余基类／测试转发。仅在 `REPLACE_ATTACK_TIANQI_VIEW` 为真且 `XTianqiSkills.cards_on()`（天启篇）时把装备过 `XTianqiSkills.gear_view(e)`；西游档跳过该分支零改动，天启篇仅影响覆盖表含 `Replace Attack` 的 5 件武器（78/92→10753、1620/1622/1690→10720），均有专项断言。 |
| `XActionSequence.run` / `_action_effect` / `_checkpoint` | `_action_effect` 3 处；`_checkpoint` 5 处（`git grep -nE '[^[:alnum:]_]_checkpoint[[:space:]]*\(' -- '*.gd'`） | ① `action_sequence.gd:117-122` 与 T780 `XRimuru.compact_seq_active` 并存不互斥；② `_action_effect` 接入 `XXiaoyao.run_action_effect`（`COMPACT_SEQ=false` 时另三开关独立生效，全关早返）；③ `_checkpoint` 在真正跑过公共事件（`had_reserved or not ev.is_empty()`）后先调 `XXiaoyao.invalidate_damage_cache(logic)` 再判 `ev.is_empty()`，静默无日志事件同样作废外层伤害查表。 |
| `XBattleLogic._apply_core` | 4 处（`git grep -nE '[^[:alnum:]_]_apply_core[[:space:]]*\(' -- '*.gd'`） | ①② `battle_logic.gd` 内部 `apply_action`/`_apply_core`、③④ `battle_logic.gd` 与测试转发。仅当 `XXiaoyao.is_light_fallback(self)` 为真（即西游档李逍遥 `9926` 退回逐段且 `LIGHT_EXTRA=true`）时临时开启 `_action_resources.light = true` 并跳过 `effectJournal.duplicate(true)`，其余所有行动零改动。 |
| `XBattleScene._hit_visual` | 13 处（`git grep -nE '[^[:alnum:]_]_hit_visual[[:space:]]*\(' -- '*.gd'`） | 全部 13 处均在 `modes/xiyou/battle/battle_scene.gd` 内部与测试调用。本次读取可选键 `combo_hits`（默认 1）、`extra_popups`（默认空）、`suppress_main_popup`（默认 `false`），受伤动作补判仅在 `XXiaoyao.BATCH_HITS` 为真且日志显式带 `batched_damaged == true` 时生效，不触碰既有的 `combo_hp` 字段。 |
| `XComboCounter.applied` | 35 处粗数（`git grep -nE '[^[:alnum:]_]applied[[:space:]]*\(' -- '*.gd'`，含同名方法；`combo.applied` 实际仅 2 处：`battle_scene.gd:2904`、`tests/xiyou_t714_amulets.gd:164`） | 在参数列表末尾新增默认参数 `count := 1`，原 5 参调用方零改动；仅 `battle_scene.gd` 透传 `combo_hits` 以便合批单条日志正确累加连击数。 |
| `XSequencePlayer._play_results` / `_play_results_chunk` | `_play_results` 6 处（全在 `sequence_player.gd` 内）；`_play_results_chunk` 2 处（`_step` 与 `_exec("ACTION EFFECT")`） | ① 合并保留 T766 更严格的 `compact_hit` 守卫（兼容 T780）；② **R3 限定作用域与开关**：`_exec("ACTION EFFECT")` 仅在 `XXiaoyao.COMPACT_SEQ and bool(e.get("split_reactions", false))` 时进入 `_play_results_chunk`（仅西游档李逍遥紧凑分片打 `split_reactions` 标记），非李逍遥技能、天启篇以及关闭 `COMPACT_SEQ` 时 100% 沿用拆段前 `_play_results(_results()); return true` 路径；③ 西游档李逍遥紧凑分片内含 ≥ 2 次 `counter`/`reflect` 时在第二次反击／反射组前拆段暂存 `_pending_results`，`after_hit` 反击连同前一条触发主击一起切出，保持 `pushBaseLine`/`popBaseLine` 数量严格相等且无下溢。 |
| 新增模块与四开关 `XXiaoyao.BATCH_HITS`／`LIGHT_EXTRA`／`POPUP_CAP`／`COMPACT_SEQ`（默认全 `true`） | 仅 `xiaoyao.gd`、`action_sequence.gd`、`battle_logic.gd`、`battle_scene.gd`、`sequence_player.gd`、`tests/xiyou_xiaoyao_batch.gd`、`tests/t766_xiaoyao_lag.gd` 引用 | 四开关均真正独立可回退为 `false`（关闭 `COMPACT_SEQ` 同时关闭精简演出与西游档紧凑分片反击拆段，且不绕过另三开关；关闭 `LIGHT_EXTRA` 恢复完整 `effectJournal`）；**R3 修正后**反击拆段已并入 `COMPACT_SEQ` 且仅限西游档李逍遥紧凑分片，四开关全关时（含反击拆段在内）100% 回到原行为，且合批／免快照／限弹／反击拆段均仅西游档生效，不污染天启篇或任何其他角色。 |

## 排查与修前修后耗时对比

### 1. 李逍遥（Actor 165）全部多段技能段数清单

| 档位／技能 | 范围 | 单次结构（`yepSeq`） | 单次段数 | 连击放大后段数（8 敌 Troop 357） |
| --- | --- | --- | --- | --- |
| 西游档 `9926 万剑归宗`（无专武） | 敌方全体 | `whole` 1 ＋ `target` 10（156 帧 `wait` ＋ `Anim 1035`） | 11 段 | `times=1`：每敌 11 段 / 8 敌 **88 段** |
| 西游档 `9926 万剑归宗`（专武 78/92＋人剑合一 `State 2564`） | 敌方全体 | 同上（`<Replace Attack: 9926>`，`attack_times_add +3`） | 11 段 × `times` | `times=4`：每敌 44 段 / 8 敌 **352 段**；叠装/道法 `times=8/12/20`：每敌 88/132/220 段 / 8 敌 **704 / 1,056 / 1,760 段**（加再动一回合 2～3 动） |
| 天启篇 `10751 御剑术` | 单体 | 1 段 | 1 段 | 单体 1 段（无卡顿） |
| 天启篇 `10752 酒神咒` | 单体 | 3 段 | 3 段 | 单体 3 段（无卡顿） |
| 天启篇 `10753 万剑归宗·三段`（专武 78/92 普攻） | 敌方全体 | `whole` 1 ＋ `target` 2（保留 156 帧 `wait` ＋ `Anim 1035`） | 3 段 × `times` | 人剑合一 +1 → `times=2`：每敌 6 段 / 8 敌 **48 段**（修前因 `replace_attack_objects` 未过 `gear_view`，错打 `9926` 达 8 敌 **160 段**） |
| 天启篇 `9926 万剑归宗`（主动全体） | 敌方全体 | `whole` 1 ＋ `target` 9（156 帧 `wait` ＋ `Anim 1035`） | 10 段 | 非普攻 `times=1`：每敌 10 段 / 8 敌 **80 段** |

### 2. 修前 vs R1 vs R3 返修后单次出招耗时对比（8 敌 Troop 357，`--headless --audio-driver Dummy`）

| 场景 | 段数（每敌 / 8 敌） | 修前逻辑 `act_ms` | R1 / R3 修后逻辑 `act_ms` | R3 逻辑提速 | 修前画面 `play_wall_ms`（帧数） | R1 / R3 修后画面 `play_wall_ms`（帧数） | R3 画面提速 | 修前 → R3 修后 `frame_gap_max_ms`（>100ms 帧） |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 西游 9926 无专武 `times=1` | 11 / 88 | 431.8 ms | 142.4 / **127.3 ms** | **3.4×** | 21.79 s（1,307 帧） | 2.89 / **2.88 s**（173 帧） | **7.6×** | 71.5 → **73.2 ms**（0 帧） |
| 西游 9926 戮仙剑 `times=4`（默认速 4，关动画） | 44 / 352 | **1,829.4 ms** | 141.5 / **122.0 ms** | **15.0×** | **84.62 s**（5,075 帧） | 2.88 / **2.89 s**（173 帧） | **29.3×** | **186.4 → 50.1 ms**（1 → 0 帧） |
| 西游 9926 戮仙剑 `times=4`（4 倍速 1，关动画） | 44 / 352 | **1,829.4 ms** | 141.5 / **122.0 ms** | **15.0×** | **54.70 s**（3,279 帧） | 2.71 / **2.72 s**（163 帧） | **20.1×** | **182.0 → 59.4 ms**（1 → 0 帧） |
| 西游 9926 戮仙剑 `times=4`（默认速 4，开动画） | 44 / 352 | **1,829.4 ms** | 141.5 / **122.0 ms** | **15.0×** | 33 次动画（>85 s） | 4.70 / **4.70 s**（282 帧，2 次动画） | **>18×** | **55.0 ms**（0 帧） |
| 西游 9926 戮仙剑 `times=8` | 88 / 704 | **3,595.5 ms** | 144.9 / **125.1 ms** | **28.7×** | 估算 ~169 s | 同结构 173 帧（~2.9 s） | **~58×** | — |
| 西游 9926 戮仙剑 `times=12` | 132 / 1,056 | **4,848.1 ms** | 146.9 / **133.7 ms** | **36.3×** | 估算 ~254 s | 2.89 / **2.89 s**（173 帧，每敌限 96 弹，drain 1.33 s） | **~88×** | **54.4 ms**（0 帧） |
| 西游 9926 戮仙剑 `times=20` | 220 / 1,760 | **8,122.1 ms** | 159.5 / **141.1 ms** | **57.6×** | 估算 ~423 s | 同结构 173 帧（每敌限 96 弹） | **~146×** | — |
| 天启 10753 专武普攻 `times=2`（修前错打 9926 160 段；10753 `times=1` 24 段） | 6 / 48（修前错 160 / 24） | 1,640.6 ms（错 9926） / 256.8 ms（24 段） | 502.5 / **468.5 ms**（48 段） | **3.5×**（较错 9926） | 41.11 s（2,467 帧，错 9926） / 14.45 s（867 帧，24 段） | 3.22 / **3.21 s**（193 帧） | **12.8× / 4.5×** | **171.5 → 51.8 ms**（2 → 0 帧） |
| 天启 9926 主动 `times=1` | 10 / 80 | 586.2 ms（80 段） | 833.3 / **808.7 ms**（80 段，含完整钩子逐段保真） | — | 41.11 s（错 160 段） / 估算 ~21 s（80 段） | 3.35 / **3.36 s**（201 帧） | **~6.3×** | **171.5 → 50.0 ms**（2 → 0 帧） |

> 同步复测 `tests/t780_rimuru_lag.tscn`（8 敌 Troop 357 全部 6 招开/关动画、4 倍速及 +3/+7 连击）：全部 `frames_over_100ms = 0`，`frame_gap_max_ms` 保持 `22.2～35.4 ms`（神之怒开动画 `1,162.6 ms` / 70 帧，4 倍速 `1,086.7 ms` / 66 帧），与 T780 基线一致无回退。

## R2 返修明细（针对小o R1 复核两项 P2）

| 退回项 | 根因与修复 | 源码位置 | 新增专项与反向验证 |
| --- | --- | --- | --- |
| **P2-1 公共事件改动目标后合批用旧伤害** | R1 分片内允许执行公共事件检查点，若事件用 336 原地变身或静默改变量/属性（不改目标对象/状态/buff，甚至 `ev` 为空无可见日志），外层行动 `dmg_cache` 仍命中旧查表。新增 `XXiaoyao.invalidate_damage_cache(logic)` 沿 `_xiaoyao_act` 栈清空当前及全部外层行动 `dmg_cache`，在 `XActionSequence._checkpoint()` 真正执行公共事件后（`had_reserved or not ev.is_empty()`，早于 `if ev.is_empty(): return`）立即作废查表；同步将 `t.enemy_id` 加入 `_cache_sig()`。 | `modes/xiyou/core/xiaoyao.gd:94–106,784`；`modes/xiyou/battle/action_sequence.gd:398–404` | `tests/xiyou_xiaoyao_batch.gd` `r2_p2_1_336_*`（两敌 `嘤嘤怪→哥布林` 336 原地变身、万剑归宗 `times=4`，验证变身后首个重用非零档位伤害、40 段全量伤害、B 最终 HP、伤害账与 RNG 均与逐段路径一致）＋`r2_p2_1_silent_ce_invalidates_cache`（静默 122 改变量事件 `ev=[]` 仍清空毒化缓存）；`反向验证.py` 去掉作废调用后**咬住了**。 |
| **P2-2 同一分片多次反击画面互相覆盖** | 同一条紧凑 `ACTION EFFECT` 内 A、B 两次反击被 `_play_results` 同帧遍历，后一次 `counter` 立即覆盖 `scene._banner`、`wait_count` 并同帧启动两次反击动画。在 `XSequencePlayer` 新增 `_pending_results`、`_split_before_next_reaction` 与 `_play_results_chunk`：当单条 `ACTION EFFECT` 含 ≥ 2 次 `counter`/`reflect` 时，在第二次反击／反射组前（`after_hit` 连同前一条触发主击 `hit` 一并保留给下一段以维持外层基线成对）拆段暂存并交还播放循环；待前一次反击横幅、等待、攻击动画与日志方法队列完成后再播下一段；0/1 次反击完全沿用原路径。 | `modes/xiyou/battle/sequence_player.gd:41–43,112–116,360–361,513–539` | `tests/xiyou_xiaoyao_batch.gd` `r2_p2_2_*`（两敌非必中物理变体、`CombatSkillAnimation=true`，确认 A/B 反击落同一紧凑 `ACTION EFFECT`，经 `XSequencePlayer` 逐帧核实 A/B 各有可见播报横幅且全部反击动画窗口严格先后不重叠、B 播报与动画均始于 A 动画结束后；另验非 `after_hit` 拆段下标）；`反向验证.py` 去掉拆段后**咬住了**。 |

### 与 T780（dev.1070）重叠文件合并说明

已将 `github/main`（`bb96f8216`，含 T780）合入本分支 `luiluu/t766`（合并提交 `d50495cd4`），三处重叠文件均已无损合并、无任何冲突遗留：
- `modes/xiyou/core/damage.gd`：T780 已包含 `_batch_report`/`_capture_report` 超集实现，全量沿用 `main`（本分支与 `main` 零差异）。
- `modes/xiyou/battle/sequence_player.gd`：合并保留 T766 更严格的 `compact_hit` 守卫（兼容 T766 与 T780），并叠加 R2 `_play_results_chunk` 多次反击拆段。
- `modes/xiyou/battle/action_sequence.gd`：`XXiaoyao.compact_active`（`whole`/`target`）与 `XRimuru.compact_seq_active`（`target`）并存；`_checkpoint` 作废伤害查表仅影响李逍遥。

## R3 返修明细（针对 cc R2 复核报告 P2／P3-1／P3-3；P3-2 不动）

| 退回项 | 根因与修复 | 源码位置 | 新增专项与反向验证 |
| --- | --- | --- | --- |
| **P2 反击拆段改变非李逍遥全体技能演出节奏且无开关** | R2 在 `XSequencePlayer._exec("ACTION EFFECT")` 无条件调 `_play_results_chunk`，导致非李逍遥全体物理/魔法技能及天启篇也会把同帧反击拆成串行。改为仅在 `XXiaoyao._emit_chunked_effects` 西游分支与 `_run_mid_checkpoint` 西游分支给紧凑分片的 `ACTION EFFECT` 标 `split_reactions = true`，`sequence_player.gd` 仅当 `XXiaoyao.COMPACT_SEQ and bool(e.get("split_reactions", false))` 时才走 `_play_results_chunk`，其余技能、天启篇与关 `COMPACT_SEQ` 全部回到拆段前 `_play_results(_results()); return true` 行为。 | `modes/xiyou/core/xiaoyao.gd:448–450,535–539`；`modes/xiyou/battle/sequence_player.gd:41–43,361–365` | `tests/xiyou_xiaoyao_batch.gd` 新增 `r3_p2_non_xiaoyao_160_whole_two_counters`、`r3_p2_non_xiaoyao_160_counters_same_frame_spd1`（真 4 倍速两次反击均第 59 帧同帧开始）、`r3_p2_non_xiaoyao_160_counters_same_frame_spd4`（默认速 4 两次反击均第 134 帧同帧开始）、`r3_p2_tianqi_no_split_reactions`（天启篇 `10753` 不标 `split_reactions`）、`r3_p2_compact_seq_off_no_split`（关 `COMPACT_SEQ` 时即使带标记也不拆段）；`反向验证.py` 去掉作用域与开关守卫后**咬住了**。 |
| **P3-1 `after_hit` 反击拆段基线配对缺测试覆盖** | 原 `r2_p2_2` 未核对 `pushBaseLine`/`popBaseLine` 次数，把 `return i - 1` 改成 `return i` 时 `base_lines` 静默回退导致测试没咬住。新增测试子类 `_BaseLineCountingPlayer` 统计真实 `after_hit` 拆段播放期间实际执行的 `pushBaseLine`/`popBaseLine` 数量与基线栈下溢，并与拆段前 `_play_results` 的基线数逐项比对。 | `tests/xiyou_xiaoyao_batch.gd`（`_BaseLineCountingPlayer` 与 `r3_p3_1_after_hit_split_baseline_balanced`） | 断言 `after_hit_cnt >= 2`、拆段前 `pre_push == pre_pop`、拆段后 `post_push == post_pop == pre_push == pre_pop`、`underflow == 0`、`base_lines.is_empty()`；`反向验证.py` 将 `return i - 1` 改为 `return i` 后**咬住了**。 |
| **P3-3 交付单「四开关全关 100% 回到原行为」口径更正** | R2 反击拆段未受开关控制致该表述失实。R3 已将反击拆段限定为仅西游档李逍遥紧凑分片且受 `XXiaoyao.COMPACT_SEQ` 开关控制，按改后实情同步更正交付单「变更记录草稿」「优化登记草稿」与「动了的共用函数和开关」各处表述。 | `00_项目管理/交付/luiluu_t766.md` | 配合 `r3_p2_compact_seq_off_no_split` 与既有四开关独立回退断言实证。 |

## 待交叉核查（核心文件清单）

本次 R3 改动仅触及以下 3 个文件（P3-2 未动，未改其它文件）：
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xiaoyao.gd`（R3 仅在西游档紧凑分片 `_emit_chunked_effects` 与 `_run_mid_checkpoint` 标 `split_reactions = true`，天启篇不标）
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/sequence_player.gd`（R3 `"ACTION EFFECT"` 仅当 `XXiaoyao.COMPACT_SEQ and bool(e.get("split_reactions", false))` 时进 `_play_results_chunk`，其余技能与天启篇回拆段前行为）
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xiaoyao_batch.gd`（R3 新增 6 项断言：非李逍遥 160 万剑诀逐帧同帧反击、天启篇与关 `COMPACT_SEQ` 不拆段、`after_hit` 拆段前后 `pushBaseLine`/`popBaseLine` 数量相等与零下溢）

## 验证

- **R3 指定专项（`并行测试.py --jobs 2 --full`，共 8 场景 263 秒全部通过）**：
  - `tests/xiyou_xiaoyao_batch.tscn`：**183 / 183 通过**（104 秒，含 R0 143＋R1 26＋R2 8＋R3 新增 6 项：`r3_p3_1_after_hit_split_baseline_balanced`、`r3_p2_compact_seq_off_no_split`、`r3_p2_non_xiaoyao_160_whole_two_counters`、`r3_p2_non_xiaoyao_160_counters_same_frame_spd1`、`r3_p2_non_xiaoyao_160_counters_same_frame_spd4`、`r3_p2_tianqi_no_split_reactions`）。
  - 奈叶相关专项：`tests/xiyou_nanoha.tscn` **311 / 311 通过**（19 秒）、`tests/xiyou_nanoha_batch.tscn` **99 / 99 通过**（29 秒）、`tests/t730_nanoha_lag.tscn` **1 / 1 通过**（72 秒）。
  - 利姆露相关专项：`tests/xiyou_rimuru_rework.tscn` **945 / 945 通过**（175 秒）、`tests/xiyou_rimuru_perf.tscn` **68 / 68 通过**（14 秒）、`tests/t780_rimuru_lag.tscn` **1 / 1 通过**（43 秒）。
  - 李逍遥性能探针：`tests/t766_xiaoyao_lag.tscn` **1 / 1 通过**（55 秒），R3 前后耗时对照见上表，确认卡顿收益未丢。
  - **R3 反向验证（`反向验证.py`，专项 `xiyou_xiaoyao_batch`）**：① P3-1 把 `sequence_player.gd` 中 `return i - 1` 改为 `return i` → **咬住了**；② P2 去掉 `XXiaoyao.COMPACT_SEQ and bool(e.get("split_reactions", false))` 守卫 → **咬住了**。
- **既有 R2 专项与云端基线**：R2 已过 `xiyou_sequence_visual` 73/73、`xiyou_t707_seq_ce` 195/195、工具回归 25/25、云端 `--affected` 677 场景 16 片全过（run `48293989275`）；按 R3 派单要求不重跑大选测，批次由云端全量统一跑。
- **截图**：不涉及界面视觉改版，无新增截图。
- **R3 工具与门禁**：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1,393 个 `.gd`，0 个问题。
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（102 个脚本，1,087 个函数齐备）。
  - `python3 03_再刷重制_Godot/07_开发环境/回退开关覆盖.py`：退出码 0，无新增缺口。
- **交付自检**：本交付单提交后运行 `python3 03_再刷重制_Godot/07_开发环境/交付自检.py`（退出码 0）。

## 本分支提交

- `0dba4c6e7` T766：李逍遥多段攻击合批／免快照／弹字限量96／精简演出及天启专武普攻修复
- `64187bf00` T766：补充交付单（含修前修后实测与云端 full 选测 48238281764 结果）
- `dd421d343` T766 R1：修狂妄首领分段／公共事件检查点／实时快照与反击日志及四项 P3
- `9a5df079e` T766 R1：更新交付单（含 P1/P2/P3 返修明细、169/169 专项、卡顿重测与云端 full 选测 48250738065 结果）
- `52384eec8` T766 R2：修公共事件后伤害查表作废与同分片多次反击逐帧不覆盖及两项专项
- `d50495cd4` T766 R2：合入 github/main（含 T780 dev.1070，保留 T780 damage.gd 并合并 sequence_player.gd compact_hit 守卫）
- `3ffe7a509` T766 R2：更新交付单（含两项 P2 返修明细、T780 合并说明、177/177 专项与云端 affected 677 场景全过 run 48293989275 结果）
- （本提交）T766 R3：反击拆段限定西游档李逍遥紧凑分片并纳入 COMPACT_SEQ 开关、补 160 万剑诀同帧反击与 after_hit 基线配对断言及更新交付单
