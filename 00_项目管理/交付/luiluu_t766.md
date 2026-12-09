# 交付：luiluu/t766

- 车道／工作者：T766 李逍遥多段攻击卡顿／小A（Neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T766：李逍遥多段攻击合批／免快照／弹字限量 96／精简演出及天启专武普攻修复（dev.待定）

- **排查与定位**：先核实李逍遥（Actor 165）全部多段技能段数并四维分解卡顿：
  - 西游档 `9926 万剑归宗`（`scope=2` 敌方全体，必中物理）：`yepSeq` 为 `whole` 1 段 ＋ `target` 10 段共 11 段/次（`target` 含 `Animation 1035` 与 10 处 `wait` 合计 156 帧）；专武 `78 戮仙剑`/`92 天外天·轩辕剑` 带 `<Replace Attack: 9926>` 且被动 `9930 人剑合一` 开战挂 `State 2564`（`attack_times_add +3`），裸装装专武即 `times=4`（每敌 44 段、8 敌 352 段），叠连击可达 `times=8～20+`（每敌 88～220 段、8 敌 704～1,760 段）。
  - 天启篇：`10751 御剑术` 1 段、`10752 酒神咒` 3 段、`10753 万剑归宗·三段`（专武 78/92 设计普攻，全体 3 段/次，`times=2` 8 敌 48 段，序列保留 156 帧等待）、`9926 万剑归宗`（非普攻，全体 10 段/次，`times=1` 8 敌 80 段）。同时查出天启篇真 Bug：`actor.gd` `replace_attack_objects()` 读了未过 `XTianqiSkills.gear_view()` 的 `equip_list()`，导致天启篇装 78/92 时普攻仍为 10 段 `9926`（×2＝8 敌 160 段），未切换为 3 段 `10753`（同步修复白晶晶穿肠 `1620/1622/1690` 的 `<Replace Attack: 10720>`）。
  - 四维卡顿根因：① **动画与序列等待（占 97% 墙钟耗时）**：`target` 阶段对 `all_targets`（`8×times`＝32～160 项）逐项重播 32～160 次 `Animation 1035` ＋ 156 帧 `wait` ＋ 每段 7 帧 `_push_results` 空日志等待，裸装专武 `times=4` 单次出招耗时 `5,075 帧 = 84.62 秒`（4 倍速仍 `54.70 秒`）；② **逻辑结算**：单段 `_invoke` `4.74 ms`（西游档）/ `10.25 ms`（天启篇），其中 `_damage_value`（`XModuleRegistry.dispatch` 反复深拷贝冻结）占 65%、`views([e, a])` 占 13.5%、`gain`＋快照＋钩子占 21.5%，`times=4～20` 纯逻辑 `1.83～8.12 秒`；③ **快照**：单次 `snapshot` `12.7 µs` 叠加 `views` `643 µs` 与 `effectJournal.duplicate(true)`，1,760 段仅 `views` 超 `1.13 秒`；④ **弹字**：提速后单敌 132～220 段（叠加轮回 1460/1461 附伤可达 660 段）按 1 帧 1 弹将拖尾 3～11 秒。
- **修改（照 T730 奈叶思路 / D319，全开关独立可回退，见 `O-待定-1`、`O-待定-2`）**：
  - 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xiaoyao.gd`（`XXiaoyao`）四项独立开关（默认全 `true`）：
    1. `BATCH_HITS`（合批）：西游档李逍遥 `9926` 守卫全过时，同目标连续多段复用 `XDamage` 预备帧并按 `(roll∈0..9, crit)` 懒查表，严格按原序消费 8 次随机流抽取（`reflection/counter/hit/evade/critical/formula/variance_a/variance_b`），逐段浮点模拟减血、`record_hp` 累加与受伤充 TP，合并为 1 次 `gain`，跨 `whole`/`target` 复用查表缓存；涉及原生护盾、护盾账本、异化包装、受伤解状态、免疫/死斗/自动复活等守卫时自动退回逐段，实际伤害与击杀判定按位零改动。
    2. `LIGHT_EXTRA`（免快照）：西游档 `9926` 合批扣血与逐段兜底期间开启 `XResourceContext.light = true` 免拍 `before/after` 快照、跳过 `effectJournal.duplicate(true)`、同目标连续逐段仅末段拍 `views`。
    3. `POPUP_CAP`（弹字上限 96，D319）：西游档 `9926` 单次行动每目标最多显示 96 个 HP 伤害数字（保留暴击样式，与轮回 1460/1461 等后置附伤共用同一 96 上限），超出段数照常结算不弹字。
    4. `COMPACT_SEQ`（精简全体演出＋分片停点）：李逍遥全体剑招（西游档 `9926`、天启篇 `9926`/`10753`）将 `target` 阶段逐目标重播的剑雨合并为 1 轮全体剑雨动画，并按分片停点（西游档每 4 敌、天启篇每 3 段，停点间 `WAIT 1`）摊平单帧耗时，且对标记 `compact_hit` 的中间段跳过 7 帧空日志等待；结算顺序、目标顺序、随机流与伤害击杀完全不变。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/damage.gd`：`XDamage._calculate` 支持内部可选键 `_batch_report`/`_capture_report` 供合批复用预备帧；未传时零变化。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/actor.gd`：新增 `XActor.REPLACE_ATTACK_TIANQI_VIEW := true`，天启篇（`XTianqiSkills.cards_on()`）下 `replace_attack_objects()` 过 `XTianqiSkills.gear_view(e)`，修通专武 78/92→`10753` 与白晶晶 1620/1622/1690→`10720`；西游档零改动。
  - 接线文件：`modes/xiyou/battle/action_sequence.gd`、`battle_logic.gd`、`battle_scene.gd`、`combo_counter.gd`、`sequence_player.gd`。
- **实测收益（8 敌大敌群 Troop 357）**：
  - 西游档 `9926` 裸装戮仙剑 `times=4`（352 段）：逻辑 `1,829.4 ms → 143.9 ms`（**12.7×**），画面默认速 `84.62 s → 2.89 s`（**29.3×**），4 倍速 `54.70 s → 2.70 s`（**20.2×**），最大帧间隔 `186.4 ms → 65.0 ms`（>100ms 帧 `1 → 0`）；`times=20`（1,760 段）逻辑 `8,122.1 ms → 174.0 ms`（**46.7×**）。
  - 天启篇 `10753` 专武普攻 `times=2`（48 段，修前错打 160 段 `9926`）：画面 `41.11 s → 3.21 s`（**12.8×**），最大帧间隔 `171.5 ms → 50.2 ms`（>100ms 帧 `2 → 0`）；天启 `9926` 主动 `times=1`（80 段）：画面 `~21 s → 3.34 s`，最大帧间隔 `53.0 ms`。
- **测试与验证**：新增对照专项 `tests/xiyou_xiaoyao_batch.tscn` **143 / 143 通过**（覆盖常规/大血量/击杀/护盾/账本/异化/轮回附伤共用 96 上限/受伤解状态/自动复活/四开关独立回退/天启专武普攻/流式一致），新增探针 `tests/t766_xiaoyao_lag.tscn`；语法检查 0 问题（1,387 个 `.gd`）、发行空壳 check 0、随机守卫 0、工具回归全过（含 `测试量数公共.py` 20/20）、回退开关覆盖 0；云端 `--mode full` 918 场景 16 片全通过（run `48238281764`）。
- 玩家可见：优化李逍遥多段剑招在战斗中的演出与结算流畅度并限制单目标单次弹字上限，解决高连击时明显卡顿的问题，实际伤害与击杀判定保持不变。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定-1 | `modes/xiyou/core/xiaoyao.gd` `XXiaoyao.BATCH_HITS`／`LIGHT_EXTRA`／`POPUP_CAP`／`COMPACT_SEQ` | 李逍遥 `9926`（及天启 `10753`/`9926`）多段全体攻击对 `8×times` 逐目标重播动画与 156 帧等待、每段逐次走完整伤害分派并拍快照弹字，裸装专武单招卡顿 84.6 秒、高连击纯逻辑超 8 秒 | 西游档 `9926` 守卫全过时同目标多段合批（按位保真伤害、随机流、TP 与击杀）、扣血免拍快照、每目标单次行动弹字上限 96（含后置附伤共占，照 D319）；李逍遥全体剑招合并为 1 轮剑雨演出并分片停点摊平单帧耗时、跳过中间段 7 帧空日志等待 | Kyo 12-09 反馈「李逍遥的攻击段数太多了也卡」，照 T730（D319）思路消除卡顿且实际伤害与击杀零改动（T766） | 单关 `XXiaoyao.BATCH_HITS = false`（回逐段）、`XXiaoyao.LIGHT_EXTRA = false`（回拍快照）、`XXiaoyao.POPUP_CAP = false`（回全弹）、`XXiaoyao.COMPACT_SEQ = false`（回原序列），四者独立 | 小A（T766） | 保留 |
| O-待定-2 | `modes/xiyou/core/actor.gd` `XActor.REPLACE_ATTACK_TIANQI_VIEW` | 天启篇 `replace_attack_objects()` 读原始 `equip_list()` 未经 `XTianqiSkills.gear_view()` 覆盖，导致戮仙剑(78)/轩辕剑(92) `<Replace Attack: 10753>` 与白晶晶穿肠(1620/1622/1690) `<Replace Attack: 10720>` 未生效，李逍遥天启普攻误打 10 段 `9926` | 天启篇（`XTianqiSkills.cards_on()`）下 `replace_attack_objects()` 改读 `XTianqiSkills.gear_view(e)`，使覆盖表中的 `<Replace Attack>` 正确生效；西游档零改动 | T766 同步排查天启篇李逍遥时查出该缺口，修正后专武普攻正确走 3 段 `10753` | `XActor.REPLACE_ATTACK_TIANQI_VIEW = false` | 小A（T766） | 保留 |

## 交接板

- 下一步：合并 `luiluu/t766` 后安排甲档交叉核查（重点核 `xiaoyao.gd` 合批与随机流对齐、`damage.gd` 预备帧复用、`actor.gd` 天启 `gear_view` 接入与 5 处战斗接线）。
- 用户试玩说明：李逍遥带戮仙剑／轩辕剑或多段连击施放万剑归宗时不再长时间卡顿，单目标单次行动最多显示 96 个伤害数字，实际伤害与击杀判定完全不变。
- 需要用户决定：无（照 T730 / D319 既定方案与默认接受的优化口径实现）。

## 进度账

- 无（战斗表现修复与缺陷修正，不改动主表／扩展账完成度口径）。

## 可优化（流程／工具／效率）

- 建议：本次排查发现西游档其他高 `attack_times_add` 叠加 `yepSeq` `target` 段多 `wait`＋全体动画的技能也可能触发同类 `all_targets` 逐目标重播放大效应；后续若再出现同类角色卡顿，可考虑在 `XActionSequence` 把 `XXiaoyao` 的「全体 `target` 动画合并＋分片停点」抽象为通用标记，由战斗专项车道评估。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDamage._calculate` | 2 处（`git grep -nE '[^[:alnum:]_]_calculate[[:space:]]*\(' -- '*.gd'`） | ① `modes/xiyou/core/damage.gd:13`（`calculate` 内部转发）、② `modes/xiyou/core/damage.gd:26`（定义）。仅在入参 `opts` 显式带内部键 `_batch_report`（复用外部预备帧）或 `_capture_report`（导出预备帧）时生效；其余所有调用方未传这两键，行为与原版逐行一致。 |
| `XActor.replace_attack_objects` / `XActor.REPLACE_ATTACK_TIANQI_VIEW` | 7 处（`git grep -nE '[^[:alnum:]_]replace_attack_objects[[:space:]]*\(' -- '*.gd'`） | ①② `battler.gd:762,764`（基类与 `_attack_skill_id_now`）、③ `actor.gd:1358`（本次修改）、④ `enemy.gd:445`（敌方覆写）、⑤⑥⑦ 其余基类／测试转发。仅在 `REPLACE_ATTACK_TIANQI_VIEW` 为真且 `XTianqiSkills.cards_on()`（天启篇）时把装备过 `XTianqiSkills.gear_view(e)`；西游档跳过该分支零改动，天启篇仅影响覆盖表含 `Replace Attack` 的 5 件武器（78/92→10753、1620/1622/1690→10720），均有专项断言。 |
| `XActionSequence.run` / `XActionSequence._action_effect` | `_action_effect` 3 处（`git grep -nE '[^[:alnum:]_]_action_effect[[:space:]]*\(' -- '*.gd'`） | ① `action_sequence.gd:212`（序列主循环分派）、② `action_sequence.gd:336`（定义）、③ `modes/xiyou/core/toji.gd`（甚尔覆写调用）。仅当出招者为李逍遥且技能为 `9926`/`10753` 时 `XXiaoyao` 才激活 `begin_action`／`run_compact_phase`／`cap_hits`，其余角色与技能均早返零变化；`end_action` 在 `run()` 出口必执行，不遗留跨行动状态。 |
| `XBattleLogic._apply_core` | 4 处（`git grep -nE '[^[:alnum:]_]_apply_core[[:space:]]*\(' -- '*.gd'`） | ①② `battle_logic.gd` 内部 `apply_action`/`_apply_core`、③④ `battle_logic.gd` 与测试转发。仅当 `XXiaoyao.is_light_fallback(self)` 为真（即西游档李逍遥 `9926` 退回逐段且 `LIGHT_EXTRA=true`）时临时开启 `_action_resources.light = true` 并跳过 `effectJournal.duplicate(true)`，函数尾立刻恢复 `was_light`，其余所有行动零改动。 |
| `XBattleScene._hit_visual` | 13 处（`git grep -nE '[^[:alnum:]_]_hit_visual[[:space:]]*\(' -- '*.gd'`） | 全部 13 处均在 `modes/xiyou/battle/battle_scene.gd` 内部与测试调用。本次仅读取日志字典里的可选键 `combo_hits`（默认 1）、`extra_popups`（默认空数组）、`suppress_main_popup`（默认 `false`）；未带这三键的全部现有日志记录行为与原版完全一致。 |
| `XComboCounter.applied` | 35 处粗数（`git grep -nE '[^[:alnum:]_]applied[[:space:]]*\(' -- '*.gd'`，含同名方法；`combo.applied` 实际仅 2 处：`battle_scene.gd:2904`、`tests/xiyou_t714_amulets.gd:164`） | 在参数列表末尾新增默认参数 `count := 1`，原 5 参调用方零改动；仅 `battle_scene.gd` 透传 `combo_hits` 以便合批单条日志正确累加连击数。 |
| `XSequencePlayer._play_results` | 6 处（`git grep -nE '[^[:alnum:]_]_play_results[[:space:]]*\(' -- '*.gd'`） | 全部在 `sequence_player.gd` 内部分派。仅当日志项显式含 `compact_hit == true`（由 `XXiaoyao` 写入，且 `COMPACT_SEQ == true`）时跳过 7 帧 `_push_results` 空日志等待；其余日志条目照旧执行，行为零变化。 |
| 新增模块与四开关 `XXiaoyao.BATCH_HITS`／`LIGHT_EXTRA`／`POPUP_CAP`／`COMPACT_SEQ`（默认全 `true`） | 仅 `xiaoyao.gd`、`action_sequence.gd`、`battle_logic.gd`、`tests/xiyou_xiaoyao_batch.gd`、`tests/t766_xiaoyao_lag.gd` 引用 | 四开关均独立可回退为 `false`，且前三个仅西游档生效，不污染天启篇或任何其他角色。 |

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

### 2. 修前 vs 修后单次出招耗时对比（8 敌 Troop 357，`--headless --audio-driver Dummy`）

| 场景 | 段数（每敌 / 8 敌） | 修前逻辑 `act_ms` | 修后逻辑 `act_ms` | 逻辑提速 | 修前画面 `play_wall_ms`（帧数） | 修后画面 `play_wall_ms`（帧数） | 画面提速 | 修前 → 修后 `frame_gap_max_ms`（>100ms 帧） |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 西游 9926 无专武 `times=1` | 11 / 88 | 431.8 ms | **137.9 ms** | 3.1× | 21.79 s（1,307 帧） | **2.87 s**（173 帧） | **7.6×** | 71.5 → **77.9 ms**（0 帧） |
| 西游 9926 戮仙剑 `times=4`（默认速 4，关动画） | 44 / 352 | **1,829.4 ms** | **143.9 ms** | **12.7×** | **84.62 s**（5,075 帧） | **2.89 s**（173 帧） | **29.3×** | **186.4 → 65.0 ms**（1 → 0 帧） |
| 西游 9926 戮仙剑 `times=4`（4 倍速 1，关动画） | 44 / 352 | **1,829.4 ms** | **143.9 ms** | **12.7×** | **54.70 s**（3,279 帧） | **2.70 s**（163 帧） | **20.2×** | **182.0 → 60.6 ms**（1 → 0 帧） |
| 西游 9926 戮仙剑 `times=4`（默认速 4，开动画） | 44 / 352 | **1,829.4 ms** | **143.9 ms** | **12.7×** | 33 次动画（>85 s） | **4.69 s**（282 帧，2 次动画） | **>18×** | **58.4 ms**（0 帧） |
| 西游 9926 戮仙剑 `times=8` | 88 / 704 | **3,595.5 ms** | **147.5 ms** | **24.4×** | 估算 ~169 s | 同结构 173 帧（~2.9 s） | **~58×** | — |
| 西游 9926 戮仙剑 `times=12` | 132 / 1,056 | **4,848.1 ms** | **154.2 ms** | **31.4×** | 估算 ~254 s | **2.86 s**（173 帧，每敌限 96 弹，drain 1.35 s） | **~89×** | **92.8 ms**（0 帧） |
| 西游 9926 戮仙剑 `times=20` | 220 / 1,760 | **8,122.1 ms** | **174.0 ms** | **46.7×** | 估算 ~423 s | 同结构 173 帧（每敌限 96 弹） | **~148×** | — |
| 天启 10753 专武普攻 `times=2`（修前错打 9926 160 段；10753 `times=1` 24 段） | 6 / 48（修前错 160 / 24） | 1,640.6 ms（错 9926） / 256.8 ms（24 段） | **510.4 ms**（48 段） | 3.2×（较错 9926） | 41.11 s（2,467 帧，错 9926） / 14.45 s（867 帧，24 段） | **3.21 s**（193 帧） | **12.8× / 4.5×** | **171.5 → 50.2 ms**（2 → 0 帧） |
| 天启 9926 主动 `times=1` | 10 / 80 | 586.2 ms（80 段） | **812.1 ms**（80 段，含完整钩子逐段保真） | — | 41.11 s（错 160 段） / 估算 ~21 s（80 段） | **3.34 s**（201 帧） | **~6.3×** | **171.5 → 53.0 ms**（2 → 0 帧） |

## 待交叉核查（核心文件清单）

本次改动涉及核心战斗结算链，请重点交叉核查：
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xiaoyao.gd`（合批守卫、随机流 8 次抽取对齐、浮点逐段减血与 `record_hp`/TP 累加、每目标 96 弹字上限、精简全体演出与分片停点）
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/damage.gd`（`_calculate` 可选键 `_batch_report`／`_capture_report`）
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/actor.gd`（`REPLACE_ATTACK_TIANQI_VIEW` 与天启 `gear_view` 接入）
- `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/action_sequence.gd`、`battle_logic.gd`、`battle_scene.gd`、`combo_counter.gd`、`sequence_player.gd`（5 处战斗接线）

## 验证

- **对照专项**：`tests/xiyou_xiaoyao_batch.tscn` **143 / 143 通过**（常规血量 `times=1/4/8/12/20`、戮仙剑与轩辕剑、超 `2^53` 大血量 `1e16`/`1e20`、首段/半路/无 `IMMORTAL` 击杀、原生护盾/护盾账本/异化镜骸/轮回困难 1460 共占 96 弹字上限/受伤解除 State 7/自动复活 2560、奈叶共享击杀、3 回合多动轨迹、四开关独立回退、天启篇 78/92→10753 与白晶晶 1620→10720 及开关回退、天启 10753/9926 紧凑演出逐位一致、`XBattleStream` 流式结算 `mismatches == 0`）。
- **性能探针**：`tests/t766_xiaoyao_lag.tscn` 无头逻辑＋画面实测完成，修前修后对比见上表。
- **截图**：不涉及界面视觉改版，无新增截图。
- **工具与门禁**：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1,387 个 `.gd`，0 个问题。
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（102 个脚本，1,087 个函数齐备）。
  - `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：通过（105 个天启篇脚本无未注明全局随机）。
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：全通过（提交前 24/25，仅 `测试量数公共.py` 因未提交报 `damage.gd ≠ HEAD`；提交 `0dba4c6e7` 后单跑 `测试量数公共.py` 20 / 20 OK）。
  - `python3 03_再刷重制_Godot/07_开发环境/回退开关覆盖.py`：退出码 0，无新增缺口。
- **云端选测（`--mode full`）**：提交 `0dba4c6e7c`（`ci-full/luiluu/t766`），整轮 **918 个场景、16 片全部通过**，最长一片 23.4 分钟；运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48238281764 。
- **交付自检**：本交付单提交后运行 `python3 03_再刷重制_Godot/07_开发环境/交付自检.py`（退出码 0）。

## 本分支提交

- `0dba4c6e7` T766：李逍遥多段攻击合批／免快照／弹字限量96／精简演出及天启专武普攻修复
- （本提交）T766：补充交付单（含修前修后实测与云端 full 选测 48238281764 结果）
