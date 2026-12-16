# 交付：luiluu/t813

- 车道／工作者：T813 非天剑唯一与妖族／魔族队伍战斗卡顿／cc（claude-opus-5-5＋medium，808d 号撞额度后换号接手）
- 状态：可合并

## 变更记录草稿

## 2026-12-16 【cc·T813·未经审查】战斗热路径提速：公式变量表免逐格查、纯公式只读窗口、独立乘区按备注记忆；非天剑*唯一中间段紧凑节奏（dev.待定）

- **为什么卡**（量数见 `03_再刷重制_Godot/04_验证/T813_非天种族/`，本机 Mac 桌面，手机按慢 5～8 倍估，**估的，没上真机**）：
  - 非天（147）「剑*唯一」（西游档 10485；旧号 10075 同招）是全体技，序列里每个目标 `move → swing → 动画 → action effect ×4`，学了 7143／7144／7145 再各加 3 段，满 13 段；8 敌就是 104 段。段数只随「学没学 7143～7145」和敌人数涨，没有追击、反击、法宝、种族带出的连带段（日志里只有 1 条 action，种族也不加段）。每段都会重挂没有提示文字的 剑*人问／乱／坏（2726／2730／2732）。
  - **画面本来就长**：每段结果日志要走 8 个方法（一帧一个），单敌 13 段 2.88 秒、8 敌 18.3 秒，几乎都是这个节奏；玩家说的「差不多 3 秒放完」就是单敌这条。
  - **每段算得也慢**：一段伤害约 6.4 毫秒（10075 约 9.5 毫秒），8 敌 104 段逻辑 0.64～1.0 秒；逐段流式结算（T225）把它摊到各段上，单次最多 9～14 毫秒，手机估 45～110 毫秒——就是「卡一下下」。逐行计时找到的大头：① 公式虚拟机每次求值都把 5000 格的变量表逐格递归查一遍「有没有对象」，约 1.1 毫秒（10075 是混合伤害，一段要求值 4 次）；② 实战求公式时物攻、魔攻、暴击各自开关一次只读窗口，整条包装链重算三遍；③ 结果里还拍一份战斗不读的 after 快照（约 0.4 毫秒）；④ 独立乘区 `_self_rates` 每段对二三十条长备注各做两次不分大小写查找（约 0.5 毫秒）。
  - **种族**：逐族各放 1／3／5 人对照无种族——魔、人、神、鬼、灵、蛮都在噪声内（±5%）；**妖族（猎物＝「猎人」）**每次行动开头要对每个活着的敌人各做一次完整伤害预演来挑猎物，预演不在只读窗口里，8 敌时每次行动多十几毫秒，5 名妖族每次行动平均 +29%（92.5→119.3 毫秒）。混编（非天＋妖 3＋魔 2）是相加，不相乘。另：自动／挂机时每人每次选招（XSmartAI.choose）约 57 毫秒，与种族无关，大头同 ①。
- **改了什么**（六个开关，都默认开、可单独回退；伤害、触发次数、随机数流水、日志与改前逐段一致，有专项断言）：
  1. `XFormulaProgram.FAST_DETACHED`（`formula_program.gd`）：`_detached` 对数组里的标量按类型直接判、只递归子数组子字典；256 格以上、全是标量的数组记一份拷贝，下次逐项相等（引擎内比较）就放行，含子数组／子字典的不记。判定结果与原写法逐项相同（含深度 64／65 边界）。
  2. `XFormulaExecution.PURE_READ_WINDOW`（`formula_execution.gd`）：status＝pure 的公式求值整条共用一个 XActor 只读窗口（O-348 同一套，窗口里有已知写入照样当场作废）。
  3. `XBattleLogic.FORMULA_NO_AFTER`（`battle_logic.gd`）：`_formula_raw` 不再要 `run_item` 结果里的 after 快照（`_formula_outcome` 只用 value 与 diagnostic）；`run_item` 加末尾可选参数 `want_after := true`，别的调用方不变。
  4. `XDamage.SELF_RATE_MEMO`（`damage.gd`）：`_self_rates` 按备注原文记下这条备注的 [物理, 元素] 倍率（没写＝null），连乘次序、取第一处匹配同原写法；只在原来的快路径（西游档）生效，天启篇不经过。
  5. `XDamage.CALC_PURE_WINDOW`（`damage.gd`）：没带 rawValue 的计算（预估、AI 估值、妖族挑猎物的逐个预演）里公式是 pure 时，整段开只读窗口（原来只有带 rawValue 或利姆露时开）。
  6. `XActionSequence.FEITIAN_COMPACT`（`action_sequence.gd`＋`sequence_player.gd` 一行）：仅西游档 147 的 10075／10485，同一组里后面紧跟下一条 ACTION EFFECT 的中间段，只有一条本人的普通命中、加减的状态都没有提示文字、无倒下、无反击反射、这一段后没有待放行的公共事件时，记 `compact_hit`（沿用 T766／T780 的接口，跳过约 7 帧的结果日志方法）＋`quiet_status`（让「状态变化」不挡紧凑，倒下照挡）＋`wait_after = 2`（沿用小猫剑圣段间 WAIT 的接法）。每组最后一段、移动、挥砍、动画照旧；段数、弹字条数不变（招没做没）。
- **快了多少**（同一台 Mac、同一种子；逻辑取 5 次中位，画面是真实 XBattleScene 带流式结算）：

| 场景（10485 剑*唯一） | 改前 | 改后 |
| --- | --- | --- |
| 画面：单敌 13 段放完 | 2.88 秒 | 1.68 秒 |
| 画面：满编 8 敌 104 段放完 | 18.28 秒 | 8.68 秒 |
| 画面：8 敌单次逐段结算最多 | 13.5 毫秒（手机估 70～110） | 9.5 毫秒（手机估 50～75） |
| 逻辑：满编 8 敌 104 段 | 678 毫秒 | 约 600 毫秒（10075：1020→550） |
| 逻辑：单敌 13 段 | 83～100 毫秒 | 71～79 毫秒（10075：128→80） |
| 妖族 ×5 队每次行动 | 119.3 毫秒 | 78.8 毫秒（无种族 92.5→75.4） |
| 自动选招每人每次（XSmartAI.choose） | 57 毫秒 | 26 毫秒 |

  完整的改前改后同表（16 个非天逻辑场景、14 个种族组合、11 个画面场景）见 `04_验证/T813_非天种族/改前改后.md`；所有逻辑场景的伤害摘要改前改后逐项相同。
- 玩家可见：天剑·非天的剑*唯一放得更快（单个敌人约 1.7 秒、一整排敌人约 9 秒，原来约 2.9 秒、18 秒），伤害数字一个不少；战斗里逐段结算和自动选招更省，妖族队伍开招前的停顿变短。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定-1 | `modes/xiyou/core/formula_program.gd` `XFormulaProgram.FAST_DETACHED` | 公式求值前逐格递归检查上下文（含 5000 格变量表）有没有对象，每次约 1 毫秒 | 标量按类型直判；256 格以上的纯标量数组与上次查过的拷贝相等就放行；判定结果逐项相同 | T813 非天剑唯一、妖族队伍、自动选招卡顿：这一步占一次公式求值的七成 | `XFormulaProgram.FAST_DETACHED = false` | cc（T813） | 保留 |
| O-待定-2 | `modes/xiyou/core/formula_execution.gd` `XFormulaExecution.PURE_READ_WINDOW` | 纯公式里每读一项能力值各开各关只读窗口 | pure 公式整条共用一个只读窗口（O-348 同一套，写入当场作废） | 同上，实战公式少算两遍包装链 | `XFormulaExecution.PURE_READ_WINDOW = false` | cc（T813） | 保留 |
| O-待定-3 | `modes/xiyou/battle/battle_logic.gd` `XBattleLogic.FORMULA_NO_AFTER` | 实战求公式时拍双方 after 快照（战斗不读） | `_formula_raw` 传 `want_after = false` 不拍 | 同上，每段省约 0.4 毫秒 | `XBattleLogic.FORMULA_NO_AFTER = false` | cc（T813） | 保留 |
| O-待定-4 | `modes/xiyou/core/damage.gd` `XDamage.SELF_RATE_MEMO` | 独立乘区每段对全部特性对象备注各做两次不分大小写查找 | 按备注原文记下解析出的倍率（数据表定值） | 同上，每段省约 0.5 毫秒 | `XDamage.SELF_RATE_MEMO = false` | cc（T813） | 保留 |
| O-待定-5 | `modes/xiyou/core/damage.gd` `XDamage.CALC_PURE_WINDOW` | 预估、AI 估值、妖族挑猎物预演时公式在只读窗口外求值 | 公式是 pure 时整段开只读窗口 | 妖族每次行动对每个敌人预演一次；自动选招 57→26 毫秒 | `XDamage.CALC_PURE_WINDOW = false` | cc（T813） | 保留 |
| O-待定-6 | `modes/xiyou/battle/action_sequence.gd` `XActionSequence.FEITIAN_COMPACT`（`sequence_player.gd` 认 `quiet_status`） | 西游档非天剑*唯一每段都走完整的结果日志方法（约 7 帧），单敌 13 段 2.9 秒、8 敌 18 秒 | 同组中间段（无提示文字的状态变化、无倒下、无反击反射、无待放行公共事件）记 compact_hit＋等 2 帧，每组末段与动画照旧 | 玩家反馈「剑唯一段数太多、3 秒放完、卡一下」；照 T766／T780 合节奏，段数与弹字不减 | `XActionSequence.FEITIAN_COMPACT = false` | cc（T813） | 保留 |

## 交接板

- 下一步：交换家核查 T813（甲档：改了 battle_logic／damage／公式 VM／行动序列与播放器）；重点核 `_detached` 大数组记忆（只记纯标量、深度条件）、两处只读窗口的放宽是否有窗口内未登记写入、紧凑条件。
- 用户试玩说明：西游档天剑·非天学满 7143～7145 后放剑*唯一：单敌约 1.7 秒、8 敌约 9 秒放完，每段数字照旧都弹；妖族队伍开招、自动战斗选招更顺。手机上「卡一下」是否明显变轻**没在真机验证**。
- 需要用户决定：无（优化默认接受；没改技能规则）。

## 进度账

- 无（性能与画面节奏，不动完成度口径）。

## 可优化（流程／工具／效率）

- 建议：逐段流式结算（T225）是画面与逻辑严格轮流，一段的结算全压在一帧里；手机上 8 敌剑*唯一每段仍估 30～50 毫秒。要再降，只能继续削单段成本（每段还剩约 5.5 毫秒：伤害钩子分派 0.4、防御 0.4、view 快照 0.6、扣血 0.4、效果 0.4……），或另做「逻辑先行一段」的流式——属架构活，建议归战斗专项车道评估。
- 建议：自动选招每人每次仍约 26 毫秒（手机估 130～210 毫秒），挂机时每回合每人一次；T811 在查挂机卡，若它没覆盖选招，可另派一单专看 XSmartAI 估值。
- 已做：探针 `04_验证/T813_非天种族/t813_feitian_race_lag.gd`（`T813_ONLY=feitian|race|scene|micro|fmicro`；拷到 `tests/_t813_probe.gd` 加一个 tscn 就能跑；`prof` 模式要配合临时逐行计时注入，见文件内 `XDamage.T8D`，平时不用）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XFormulaProgram._detached` | 12 处（`git grep -nE '[^[:alnum:]_]_detached[[:space:]]*[(]' -- '*.gd'`） | `formula_program.gd` 自身递归与 `evaluate` 2 处、`formula_context.gd` `clone_battler` 2 处（逐属性小值）、新专项 4 处；判定结果与 `_detached_slow` 逐项相同（专项 18 例含对象键、Callable、Signal、深度 63／64／65、大数组记忆后塞对象再拿掉、深处大数组），所以四处调用结果不变。 |
| `XFormulaExecution.run_item`（加 `want_after := true`） | 37 处（`git grep -nE '[^[:alnum:]_]run_item[[:space:]]*[(]' -- '*.gd'`） | 只有 `battle_logic.gd` `_formula_raw` 传 false；`smart_ai.gd`、`damage.gd eval_formula` 与 20 个测试不传＝照旧拍 after（`xiyou_formula_rest`／`xiyou_formula_effects`／`xiyou_shield`／`xiyou_boss_output_context` 读 after 的都在默认路径，已跑通过）。 |
| `XBattleLogic._formula_raw` | 7 处（同上 grep `_formula_raw`） | 战斗里 `_calculate_damage`、云裳分目标回调读 `.value`；`xiyou_tianqi_abs_skill` 只比较返回值；`_formula_outcome` 全工程只读 `diagnostic`（`battle_logic.gd` r.formulaDiagnostic）与 value。 |
| `XDamage._self_rates` | 10 处（`git grep -nE '[^[:alnum:]_]_self_rates[[:space:]]*[(]' -- '*.gd'`） | `damage.gd` 内 `_independent`／批量预备帧／`_capture` 共用；记忆只在原快路径（`SELF_RATE_FAST` 且非天启篇）内；`xiyou_tianqi_ledger` 走天启篇早退不受影响；专项逐角色比对（含带 SelfPhysRate 的 1077 状态）。 |
| `XDamage.calculate` 开窗条件 | 15 处非测试调用（`git grep -nE 'XDamage\.calculate[[:space:]]*\(' -- '*.gd'`） | 只在没带 rawValue、又不是利姆露、公式是 pure 时新开窗口：`smart_ai`／`battle_eval`／`power*`（预估）、`race_battle`（挑猎物）、`tusu`／`yunshang`／`xiaoyao`／`tianqi_*`／`xmas_gear_battle`（这几处多数带 rawValue，原来就开）；窗口内写入照旧 read_touch 作废；专项与 28 个相关专项在 `XIYOU_READ_VERIFY=1` 下逐次重算比对无不一致。 |
| `XActionSequence._run_list` | 36 处（`git grep -nE '[^[:alnum:]_]_run_list[[:space:]]*[(]' -- '*.gd'`） | 只在 ACTION EFFECT 之后、`_feitian_compact_on()`（147＋10075／10485＋西游档）为真时给本条命中加画面键；其余行动零改动（专项：其他角色 0 紧凑、天启篇 0 紧凑、关开关 0 紧凑）。 |
| `XSequencePlayer._play_results` | 10 处（`git grep -nE '[^[:alnum:]_]_play_results[[:space:]]*[(]' -- '*.gd'`） | 只多认 `quiet_status`（只有 T813 会写）：带它且未倒下时状态变化不挡 compact_hit；T766／T780 的条目不带这个键，行为不变（`xiyou_xiaoyao_batch`、`xiyou_rimuru_perf`、`xiyou_sequence_visual` 已过）。 |

## 验证

- 新专项 `tests/xiyou_t813_feitian_lag.tscn` 146/146（另在 `XIYOU_READ_VERIFY=1` 下 146/146）：六开关全开对全关，10485／10075 单敌 4 段／13 段、满编 8 敌 104 段、双方各挂 10 状态、妖／魔／混编、带 SelfPhysRate，其他角色 1:160／2:161／3:312／4:163——逐段目标、伤害、记账、暴击、状态增减、倒下、整份日志（去画面键）、全部随机数流水、行动后读数全等，段数、弹字条数相等；妖族队伍自动选招三回合全等；天启篇（454 敌群、角色普攻＋敌人纯公式技）全等且不记紧凑；`_detached` 18 例同判；真实战斗画面 13 段单敌流式零失配、帧数 173→101。
- 本机相关专项 28/28（`并行测试.py --jobs 2`，618 秒）：xiyou_t813_feitian_lag、xiyou_determinism、xiyou_rimuru_perf、xiyou_xiaoyao_batch、t766_xiaoyao_lag、t780_rimuru_lag、t730_nanoha_lag、xiyou_race_battle、xiyou_t677_race_3d、xiyou_formula_program／rest／effects／equipment、xiyou_formulas、xiyou_action_sequence、xiyou_sequence_visual、xiyou_popup_multi、xiyou_battle_stream、xiyou_cat、xiyou_param_cache、xiyou_t785_hot_gate、xiyou_alien_formula_window、xiyou_custom_damage、xiyou_t707_seq_ce、xiyou_battle_log、xiyou_nanoha_batch、xiyou_vegeta_tune、xiyou_all_scope_repeat。
- `语法检查.py` 1478 个 .gd 0 问题；`发行空壳.py check` 117 脚本 1285 函数齐。
- 云端选测（--affected，基准 c708075a2，483 场景、16 片）：通过，提交 a3a252bf9，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49715442359
- 没在手机／PC 真机上验证；手机耗时全部按桌面 ×5～8 估。

## 本分支提交

- 1b5154878 WIP: 战斗热路径（变量表、纯公式只读窗口、免 after 快照、独立乘区记忆）
- e592f7c12 WIP: 非天剑*唯一紧凑节奏、预估纯公式只读窗口、新专项
- a3a252bf9 交付单草稿与改前改后同表
- （本提交）交付单定稿
- c0533be34 T813 复核 P2-1：变量表记忆只记纯标量大数组，补 55 层含对象／66 层深度断言
- 6f8782ebd 合入 batch/xmas-1216a ded169432
- （本提交）复核修复记录

## 复核修复（2026-12-16，P2-1）

- 改法：`_detached` 只对纯标量大数组记一份浅拷贝；含子数组／子字典的大数组不记、每次照扫。旧提交说明里「深拷贝」的说法以此为准。
- 补测：55 层含对象、嵌套 66 层两条，另加真实变量表确认能记下；换回旧代码这两条报红（151/153），新代码 153/153。
- 合入 `ded169432` 后本机复跑：xiyou_t813_feitian_lag 153/153、xiyou_determinism 372/372。
- 提速：变量表检查仍约 15 微秒；8 敌放完仍 8.68 秒、单体 13 段 1.68 秒；整招计算新旧交替各跑 3 次，结算摘要全部一致，耗时在噪声内持平（量数在 `复核后量数/`）。
- 没跑：云端选测 483 场景是修复前 a3a252bf9 的结果，修复并合入批次头之后没有重跑。
