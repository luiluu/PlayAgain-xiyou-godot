# 交付：luiluu/t597

- 车道／工作者：T597 法宝浸染 J1 规则核心（cc，claude-opus-5-5＋medium，P8）
- 状态：可合并

## 变更记录草稿

## 2026-11-28 【cc·T597·未经审查】天启篇法宝浸染 J1：规则核心 XTianqiJinran（dev.待定）

- 依据：事项 96 设计稿 `天启篇_法宝浸染_v0.5.md` 定稿（分支 luiluu/fabao-jinran `574c078de`，暂不合 main）第三、五、十、十四节 J1。只管启封；西游档零改动（`XTianqi.active` 守卫，专项 `xiyou_off` 断言西游档不浸染、不写 flags、不锁）。
- 新文件 `modes/xiyou/core/tianqi_jinran.gd`（`XTianqiJinran`）：
  - 品阶四档、词条格 1／2／2／3；首次浸染 `activate`（异痕、掷第 1 格、记 `bound`，不花材料必成）。
  - 再浸一次 `advance`：一个事务里查条件→扣异源→掷成功→改品阶／残留／新格／待选→`n`+1，之后才返回给界面放演出。成功率＝min(100, 基础＋本步残留×每败加成)，三步 70+15／50+10／35+5；失败退一阶（异痕原地），蚀纹退异痕时第 2 格（当时最终选定的那条）沉睡；再升回蚀纹掷新的、和沉睡那条进二选一。
  - 洗一条 `wash`：异构后按格按轮的洗牌堆出 3 个候选（轮开始把这一格当时的合法池洗成一叠；轮中删掉不合法的、新变合法且本轮没出过的随机插进剩下的叠；叠空了从合法池随便补；同一次不重复），洗痕 +1；`spend_marks` 洗痕满 6 把一格从淡改浓。
  - 待选 `pending`／`choose`：有待选时再浸、洗、改浓一律拒绝；`choose` 只结算一次（0＝留旧的，1…＝新候选）。
  - 随机：`XTianqiRandom.save_stream(s, "jinran|角色号|n|子键")`，子键 ok／key／tone／deck；同一份档读几次、不存档重开再做，掷出一样。
  - 本命锁判定 `is_benming`（开关关着＝解除）；强化换件搬字段 `move_to`；界面预览 `preview`、`round_left`；C 案系数 `coef_pct`、词条幅度 `amp`（浓 ×125% 向下取整）给 J2／J3 用。
- 新表 `tianqi_data/jinran.json`：全整数；`material_item` 先填 0（异源物品归 J4，0 时再浸／洗一律报异源不足）。
- 开关 `XTianqiJinran.ENABLED`（O-待定）**默认 false**：J2 接线、J8 标定前不开。关时不能浸染／再浸／洗，本命锁解除，`jinran` 字段留着不读不删。
- 存档：本命实例上 `jinran`（稿第十节的字段，另加 `deck.<格>.seen`：合法池中途变了时要知道新变合法的这一轮出没出过，只加不改）；`flags.tianqi.jinran = {bound, got}`。稿里的 `ver` 用门面的分区版本 `flags.tianqi.v.jinran` 代替。
- 越界两行（协调 11-28 同意 A 案）：`core/tianqi_save.gd` 只加登记——`SECTIONS` 加 `jinran`（**不进 WIRED**、不加迁移，`after_load` 接线归 J2）；`GEAR_KEYS` 加 `jinran`（copy＝false，复制装备不带本命）。不加的话 `天启篇存档登记.py` 报错、`section()` 断言失败。
- `03_转换工具/天启篇数据校验.py` 加 `jinran.json` 规则自检（公共规矩 v1.5）：全整数、成功率与加成 1～100、每步花费不降、品阶倍率 100 起逐阶递增、四档幅度不降、第 1 格行为类和一轮候选数装得下（稿 3.6 每轮保证）。
- 专项 `tests/tianqi_jinran.tscn`：46 项全过（本机 `并行测试.py --full tianqi_jinran`）。改坏验证：关掉「新变合法的插进叠」→ 12 号块不过；再把每轮叠砍到 4 张 → 10、12 号块都不过；还原后全过。
- 没接线（J2）：`ensure_bound` 四个调用点、本命表、`fabao_param` 取系数、喂入／卖／丢拦本命、旧档迁移、眼罩特殊底本都没做；器灵词条怎么生效（J3）、异源物品与发放（J4）、界面（J5）都没做。
- 玩家可见：无（开关默认关、没有入口）。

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
| 12 | 合法池中途变化 | ✓ | `12_pool_change`（20 个 n：第 2 格一轮洗到一半时第 3 格换名，不合法的不再出、新变合法的本轮剩下两次一定出、整轮合法的全出） |

另加（稿第十四节 J1 行余下几条）：`marks_need_6`／`marks_to_nong`（洗痕满 6 改浓、清零、同名不换）、`one_commit`（n／扣款／待选／洗痕同一次提交）、`off`／`on_again`（开关往返，关时锁解除、字段留着；开回来原样）、`xiyou_off`、`copy_strips`、`move_to`、`coef_table`（4.1 表 138／172／234／300）、`amp_nong`（9.2 例随击蚀纹浓 56）、`slot1_pool`。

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

## 云端选测

- 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46131223785 ，提交 971f0731e，选测基准 964e8f120，**16 个场景全过**（3 片，最长 3.7 分钟）。
- 其中：tianqi_jinran 46/46、xiyou_tianqi_save 82/82、xiyou_tianqi_random 75/75、xiyou_tianqi_secrets 102/102、xiyou_tianqi_balance 99/99、xiyou_tianqi_brand 248/248、xiyou_tianqi_skills 252/252、xiyou_tianqi_sect_xin 33/33、xiyou_tianqi_growth_count 66/66、xiyou_tianqi_affix_text 38/38、xiyou_json_cache 106/106、xiyou_text_batch23 28/28、xiyou_event_compare／_b／_c／_d 14／6／6／6。
- 本机另跑：`语法检查.py` 0 问题、`随机守卫.py` 通过、`天启篇存档登记.py` 通过、`天启篇数据校验.py` 全部通过、`发行空壳.py check` 90 个脚本 880 个函数都有、`发行预设排除检查.py` 通过（tianqi_data/* 本就整目录排除）。没跑全量 `检查.sh`（车道按三级检查只跑专项＋选测）。
- 截图：无（没有界面）。
