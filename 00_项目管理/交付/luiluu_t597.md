# 交付：luiluu/t597

- 车道／工作者：T597 法宝浸染 J1 规则核心（初版 cc，claude-opus-5-5＋medium，P8；12-01 返修小A，Gemini 4 Neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【ag·T597·未经审查】天启篇法宝浸染 J1：规则核心 XTianqiJinran（含换家核返修，dev.待定）

- 依据：事项 96 设计稿 `天启篇_法宝浸染_v0.5.md` 定稿（分支 luiluu/fabao-jinran `574c078de`，暂不合 main）第三、四、五、十、十四节 J1，及换家核查报告 `核查_T597_小A.md`（P2×2、P3×2 返修，事项 73）。只管启封；西游档零改动（`XTianqi.active` 守卫，专项 `xiyou_off` 断言西游档不浸染、不写 flags、不锁）。
- 新文件 `modes/xiyou/core/tianqi_jinran.gd`（`XTianqiJinran`）：
  - 品阶四档、词条格 1／2／2／3；首次浸染 `activate`（异痕、掷第 1 格、记 `bound`，不花材料必成）。
  - 再浸一次 `advance`：一个事务里查条件→扣异源→掷成功→改品阶／残留／新格／待选→`n`+1，之后才返回给界面放演出。成功率＝min(100, 基础＋本步残留×每败加成)，三步 70+15／50+10／35+5；失败退一阶（异痕原地），蚀纹退异痕时第 2 格（当时最终选定的那条）沉睡；再升回蚀纹掷新的、和沉睡那条进二选一。
  - 洗一条 `wash`：异构后按格按轮的洗牌堆出 3 个候选（轮开始把这一格当时的合法池洗成一叠；轮中删掉不合法的，新变合法且本轮没出过的洗乱后在不超过本轮剩余槽位 `left×cands` 的前提下随机插进剩下的叠，绝不挤出「整轮始终合法」的旧牌，塞不下的留待下一轮；叠空了从合法池随便补；同一次不重复），洗痕 +1；`spend_marks` 洗痕满 6 把一格从淡改浓。
  - 待选 `pending`／`choose`：有待选时再浸、洗、改浓一律拒绝；`choose` 只结算一次（0＝留旧的，1…＝新候选）。
  - 随机：`XTianqiRandom.save_stream(s, "jinran|角色号|n|子键")`，子键 ok／key／tone／deck；同一份档读几次、不存档重开再做，掷出一样。
  - 本命锁判定 `is_benming`（开关关着＝解除）；强化换件搬字段 `move_to`（拦截他人本命、已有 `jinran` 字段、同实例号或已被 `bound` 占用的目标件）；界面预览 `preview`、`round_left`；C 案系数 `coef_pct`、基础幅度 `base_amp`、放大器判定 `is_amplifier`、放大池合并一次取整 `pool_amp` 及 `amp` 给 J2／J3／J5 用。
- 新表 `tianqi_data/jinran.json`：全整数；`material_item` 先填 0（异源物品归 J4，0 时再浸／洗一律报异源不足）。
- 开关 `XTianqiJinran.ENABLED`（O-待定）**默认 false**：J2 接线、J8 标定前不开。关时不能浸染／再浸／洗，本命锁解除，`bound_item`/`pending`/`round_left`/`state_of`/`book` 全部守卫，不读不写 `jinran` 分区与字段。
- 存档：本命实例上 `jinran`（稿第十节的字段，另加 `deck.<格>.seen`：合法池中途变了时要知道新变合法的这一轮出没出过，只加不改）；`flags.tianqi.jinran = {bound, got}`。稿里的 `ver` 用门面的分区版本 `flags.tianqi.v.jinran` 代替。
- 越界两行（协调 11-28 同意 A 案）：`core/tianqi_save.gd` 只加登记——`SECTIONS` 加 `jinran`（**不进 WIRED**、不加迁移，`after_load` 接线归 J2）；`GEAR_KEYS` 加 `jinran`（copy＝false，复制装备不带本命）。不加的话 `天启篇存档登记.py` 报错、`section()` 断言失败。
- `03_转换工具/天启篇数据校验.py` 加 `jinran.json` 规则自检（公共规矩 v1.5）：全整数、成功率与加成 1～100、每步花费不降、品阶倍率 100 起逐阶递增、四档幅度不降、第 1 格行为类和一轮候选数装得下（稿 3.6 每轮保证）。
- 专项 `tests/tianqi_jinran.tscn`：51 项全过（含双格换名 100 局统计回归、坏档 `seen=null` 容错、关开关全入口守卫与不污染存档、`move_to` 拦截、放大器与放大池合并封顶验证）。
- 没接线（J2）：`ensure_bound` 四个调用点、本命表、`fabao_param` 取系数、喂入／卖／丢拦本命、旧档迁移、眼罩特殊底本都没做；器灵词条怎么生效（J3）、异源物品与发放（J4）、界面（J5）都没做。
- 玩家可见：无（开关默认关、没有入口）。

## 核查退回逐条回应（核查_T597_小A.md）

| 编号 | 问题 | 改法与验证 |
| --- | --- | --- |
| **P2-1** | `tianqi_jinran.gd` `_draw` 轮中另两格都换成已出词条（+2 新合法）时，无条件插入使 `cards` 超过剩余槽位，把「整轮始终合法」的旧牌挤出本轮 | `_draw` 轮中分支先对 `cards`/`seen` 做 `is Array` 容错，计算剩余槽位 `cap = left * cands`，把新变合法且未在 `cards`/`seen` 的列表 `added` 用 `dst` 洗乱，仅把前 `maxi(0, cap - cards.size())` 张随机插进 `cards`（单格换名 +1 时 `5 < 6` 照常插进本轮；双格换名 +2 时至多插 1 张，另 1 张留待下一轮，绝不挤出旧牌）。专项新增 `12_pool_change_two_slots`（真实 `wash`+`choose` 跑 100 局统计，0/100 破 3.6 保底，且两条新合法词条在统计中均能抽到）与 `12_deck_null_seen` 坏档回归，全部通过 |
| **P2-2** | `ENABLED = false` 时 `bound_item`/`pending`/`round_left`/`book` 未守卫，仍读旧字段或经 `XTianqiSave.section` 往干净启封档写入 `jinran` 分区 | `bound_item` 首行改为 `if not on(s): return null`（连带 `pending` 恒回 `null`、`round_left` 恒回默认 `per_round=3` 且不读 `jinran`）；`book` 在 `not on(s)` 时直接返回不落盘空表 `{"bound": {}, "got": []}`；`state_of` 同步加 `ENABLED` 守卫（关时回 `{}`）。专项 `off` 改在轮中（`left=2`）且挂着 `pending` 时关开关验全入口守卫，并新增 `off_book_no_write` 验干净启封档调 `book` 零落盘（不建 `flags.tianqi.jinran` 与 `v.jinran`），开回后 `on_again` 原样恢复 |
| **P3-1** | `move_to` 未拦截目标件已是他人本命或已有 `jinran` 字段，可静默覆盖他人本命 | `move_to` 补校验：`iid == str(old.get("instanceId", ""))`、`new_item.get(FIELD) is Dictionary`、`is_benming(s, new_item)` 及 `iid` 已被 `bound` 占用时一律返回 `{"error": "新件不对"}`。专项新增 `move_to_guards` 覆盖他人本命、已有 `jinran` 字段、同实例号三种拦截并断言原双方本命不变 |
| **P3-2** | `amp()` 对放大器词条（`manying`/`juyi`/`wuding`）乘 125% 与 4.3「放大器不放大放大器」及放大池合并封顶（+50 一次取整）口径隐患 | 按设计稿 v0.5 4.3／5.2／9.2 核清并落地：① 新增 `is_amplifier(key)`（`kind == "fabao"`，即 `manying`/`juyi`/`wuding`）、`base_amp(key, tier)`（四档原始基础值）、`pool_amp(base, bonus_pct)`（合并放大百分数封顶 `amp_cap_pct`=+50 后 `base * (100 + add) / 100` 一次向下取整）；② `amp(entry, tier, extra_bonus_pct := 0)` 保持 2 参兼容：对放大器词条按「放大器不放大放大器」直接返回 `base_amp`（`manying` 30、`juyi` 6、`wuding` 50，不再 ×125%）；对 `tunyan`（表里 `amp` 为每场触发次数）按 4.3「只放大『幅度』字段，不改触发次数」直接返回 `base_amp`；其余非放大器词条把「浓」按 `+25`（`nong_amp_pct - 100`）并入放大池与 `extra_bonus_pct` 相加、封顶 +50 后一次向下取整（单条预览如 9.2 随击蚀纹浓 45×125÷100=56 照旧；叠加满盈 +30 时 80×150÷100=120 不连乘、不破顶）。专项新增 `amp_base_and_pool` 全覆盖。**交 J3c 明确两点**：`wuding` 自身为浓时不放大 +20/30/40/50，其浓(+25)是否带给开战抽出的行为词条并入放大池（合计仍封顶 +50）；`dangzai` 5.2 另有「挡的比例封顶 50%」由 J3c 二次截顶 |

## 对 T598（J2，分支 luiluu/t598）的影响评估

- **结论：J2 无需跟着改动**，所有公开接口保持向后兼容，且 `git merge-tree --write-tree luiluu/t598 HEAD` **零冲突**。
- 逐点核对：
  1. 代码位置：本轮修改集中在 `tianqi_jinran.gd` 第 107～465 行，未改末尾 `round_left`（第 483～487 行），与 `luiluu/t598` 从第 488 行起追加的 J2 接线代码无上下文冲突。
  2. P2-2（开关守卫）：`luiluu/t598` 中 `ensure_bound`／`pick_options`／`pick`／`after_join`／`retry_wear`／`after_load` 均已有 `on(s)` 前置守卫，且 `tests/tianqi_jinran_bind.gd` 在 `ENABLED = false` 下未调用 `bound_item`/`book`/`state_of`，零行为破坏。
  3. P3-1（`move_to` 校验）：`luiluu/t598` 的 `_sync_up` 只在目标强化件 `not e.get(FIELD) is Dictionary` 时调 `move_to`，且强化件为独立新实例，完全兼容。
  4. P2-1（`_draw`）与 P3-2（`base_amp`/`pool_amp`/`is_amplifier`/`amp` 可选第三参）：`luiluu/t598` 未调用 `_draw` 或 `amp`，完全兼容。

## 验收（派单 12 条，专项块名前缀对号）

| # | 验收 | 结果 | 专项块 |
| --- | --- | --- | --- |
| 1 | 材料不足 | ✓ | `1_material_short`（不扣、不掷、存档字段逐字不变）、`1_no_material_item`（表里还没异源物品号也只报不足） |
| 2 | 退到底 | ✓ | `2_fail_at_floor`、`2_slide_to_bottom`（异态连败 4 次：2,1,1,1）、`2_sleep_on_drop` |
| 3 | 三步残留交错 | ✓ | `3_res_after_4`、`3_rate_shows_res`（50＋10＝60）、`3_res_interleave`（res3 清、res4＝1、异构成功率 40）、`3_cap_100` |
| 4 | 连续读档同结果 | ✓ | `4_reload_same`（同一份档过 JSON 读两次，各再浸两次，结果、字段、余量逐字同） |
| 5 | 不存档重开掷出同结果 | ✓ | `5_no_save_same`（内存里做完 vs 读操作前的档再做）、`5_wash_same`（洗一条的候选、成色、叠也一样） |
| 6 | 有待选时禁操作 | ✓ | `6_pending_blocks`、`6_pending_blocks_marks`、`6_pending_restored`（读档后待选原样、不重掷、仍拦） |
| 7 | 跳演出只扣一次 | ✓ | `7_skip_once`（扣款、n+1 都在 advance 里一次做完；界面读 preview／pending 三遍不动存档） |
| 8 | 确认选项只结算一次 | ✓ | `8_choose_once`、`8_keep_old` |
| 9 | 再退到异痕时沉睡的是最终选中的第 2 格 | ✓ | `9_first_sleep`、`9_pick_offered`、`9_sleep_is_final`（A 沉睡→升回选 B→再退，沉睡的是 B） |
| 10 | 每轮每条合法词条至少出现一次 | ✓ | `10_every_round_all`（第 1 格池 7、第 2 格池 8，各 40 轮，每次 3 个不重复）、`10_left_*`（这一轮还剩 3/2/1） |
| 11 | 换格洗不推进别格的轮 | ✓ | `11_other_slot_round`（洗第 3、1 格后第 2 格的叠逐字不变、还剩 2） |
| 12 | 合法池中途变化 | ✓ | `12_pool_change`（20 个 n 单格换名）、`12_pool_change_two_slots`（100 局统计双格均换成已出词条，0/100 破保底）、`12_deck_null_seen`（坏档容错） |

另加（稿第十四节 J1 行余下几条及返修补验）：`marks_need_6`／`marks_to_nong`（洗痕满 6 改浓、清零、同名不换）、`one_commit`（n／扣款／待选／洗痕同一次提交）、`off`／`off_book_no_write`／`on_again`（开关往返全入口守卫与不污染存档，开回原样）、`xiyou_off`、`copy_strips`、`move_to`／`move_to_guards`、`coef_table`（4.1 表 138／172／234／300）、`amp_nong`／`amp_base_and_pool`（9.2 例随击蚀纹浓 56、放大器不放大放大器、吞咽次数不放大、4.3 放大池合并封顶 +50 一次取整）、`slot1_pool`。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `modes/xiyou/core/tianqi_jinran.gd` `XTianqiJinran.ENABLED` | 启封没有法宝浸染，专属法宝拿不全（稿第二节） | 法宝浸染规则核心（本命、品阶、异化残留、二选一、洗一条）；J1 只有规则，**默认关**，J2 接线、J8 标定后再开 | 事项 96 设计稿 v0.5 定稿（Kyo 11-28） | `XTianqiJinran.ENABLED = false`（现即默认） | cc | 保留 |

## 交接板

- 下一步：J2 接线（`ensure_bound` 四个调用点、本命表、`fabao_param` 取 `coef_pct`、`XFabaoFeed.reason` 与卖／丢调 `is_benming`、`after_load` 迁移、把 `jinran` 加进 `XTianqiSave.WIRED`）；J4 建异源物品后把号填进 `jinran.json` 的 `material_item`。
- 用户试玩说明：无（开关默认关）。
- 需要用户决定：无。

## 进度账

- 天启篇·启封 法宝浸染：设计定稿 → 规则核心 J1 完成（未接线、开关关）。

## 可优化（流程／工具／效率）

- 建议：`XState.to_dict()` 和内存里的装备字典共用引用（不深拷贝），测试里「先 to_dict 拍档、再在内存里操作」会改到拍下的档，本单就踩了一次（改成当场过 JSON 拍下）。真存档 `XSave` 当场 `JSON.stringify` 不受影响。可在车道须知「测试写法」加一句，归文档车道。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiSave.SECTIONS`（加 `jinran` 一行） | 门面内 `registered`／`is_array`／`section`／`version`／`set_version`／`versions`／`_migrate` 7 个函数 12 行读，另 `tests/xiyou_tianqi_save.gd` 2 行（`git grep -n 'XTianqiSave.SECTIONS\|^\s.*SECTIONS' -- 'modes/xiyou/core/tianqi_save.gd' 'tests/xiyou_tianqi_save.gd'`） | `_migrate` 只遍历 `WIRED`，`jinran` 不在里面 → 不迁移；`versions` 只列档里已存在的分区，老档没有 `jinran` → 结果不变；`section` 只有本单新代码以 `"jinran"` 调。老档读入零变化 |
| `XTianqiSave.GEAR_KEYS`（加 `jinran` 一行） | `strip_on_copy` 1 处读（`git grep -n 'GEAR_KEYS' -- '*.gd'`），它的调用方是魔冠重发、云裳发货、仓库原版复制 | 只多删一个 `jinran` 键；现有装备上没有这个键（开关关、没接线不会写），复制结果不变 |
| `XTianqiJinran.ENABLED`（新开关，默认 false，O-待定） | 新文件 | 总装合并时换 O 号登记优化登记；默认关，回退＝保持 false |

## 本分支提交

- 971f0731e T597 法宝浸染 J1 规则核心：XTianqiJinran、jinran.json、专项 46 项（开关默认关，未接线）
- a145aaa9a..c7b844ab0 T597 交付单：云端选测与优化登记草稿
- 本次提交（小A 返修）：修换家核 P2×2、P3×2，专项扩至 51 项（含双格换名 100 局统计回归）

## 验证（含返修后本机选测）

- **返修后本机专项**：`并行测试.py --full ... tianqi_jinran` → `tianqi_jinran.tscn` **51/51 通过**（24 秒）。
- **返修后本机选测全套**：`03_再刷重制_Godot/07_开发环境/检查.sh --affected 964e8f120` → **全部通过**（退出码 0）：
  - 文档与登记：JSON、链接、开发编号（dev.976）、探针登记、天启篇存档登记、随机守卫全部通过。
  - 语法检查：1289 个 `.gd`，0 问题。
  - Godot 场景（16 个选测场景全覆盖）：实跑 5 个全过（`tianqi_jinran` 51/51、`xiyou_event_compare` 14/14、`_b` 6/6、`_c` 6/6、`_d` 6/6，用时 251 秒），另 11 个未受改动影响的场景沿用 `c7b844ab0` 本机通过记录。
  - 发行空壳与导出守卫：`发行空壳.py check` 通过（90 个脚本、880 个函数齐全，`show XTianqiJinran` 仅保留类声明与 `_RELEASE_STUB`，无泄漏）；`测试导出过滤.py`、`发行预设排除检查.py`（498 脚本/场景 × 3 预设）、`天启篇数据校验.py`、`测试合并工具` 353/353、`测试选测.py`、`测试事件探针分段.py` 等全部工具回归通过。
- **初版云端选测**（971f0731e，选测基准 964e8f120）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46131223785 ，16 个场景全过。
- 截图：无（没有界面）。
