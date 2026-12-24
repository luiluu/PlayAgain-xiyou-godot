# 交付：luiluu/t903

- 车道／工作者：启封隔离专项（小A，`gemini-4-neon` + `high`）
- 状态：可合并
- 合并范围：本分支合并 **T901（含 cc 复核退回全部返修项 P1-1～P3-3）＋ T903（启封云裳订单纯本档化＋跨存档全局变量西游／启封分档隔离）** 一并交核、合并（T901 不再单独合，原 `00_项目管理/交付/luiluu_t901.md` 及公开仓内 `协作交接/核查报告/T901_复现.md` 均已删除；核查报告已按规则写入私密仓 `协作交接/核查报告/T903_云裳与全局变量.md`）。
- 云端选测：没跑云端（派单明确要求「本机专项，不推云端」，全部 17 场相关专项及静态检查均已在本机隔离环境实跑通过）。

## 变更记录草稿

## 2026-12-24 【小A·未经审查】T901＋T903 启封头顶与云裳订单纯本档化、跨存档全局变量西游/启封隔离（dev.待定）

- 玩家可见：启封（天启篇）存档的「头顶」与云裳订单改为各档独立记录在本档内，备份或复制存档不再互相串件、串层数或误删；西游档与启封档的「头顶」在星级仓库内互相隔离（不兼容件留在仓库并提示「这件"头顶"与当前存档不相容，暂留仓库」，待小A 审），跨启封档取出层数归 0；西游档与启封档的跨存档全局变量（899/900/1476/1000、开关 2281）分文件保存互不带入，西游档行为保持不变。
- 启封「头顶」本地化（T901＋一二轮复核返修）：`XDemonCrown.TIANQI_LOCAL := true` 守卫启封档完全不读写 `crown_progress_v1.ksv`，成长记在装备实例、本地 UID 序号 `seq`、合格深渊获胜掉落序号 `drop_seq` 与 33 场保底 `pity` 记入 `flags.tianqi.crown`（已登记 `tianqi_save.gd`）。逃跑／战败／普通战斗／读档不推进 `drop_seq` 与 `pity`（P2-2），`tq_drop_roll` 种子去掉敌群号只用 `orb_seed`＋`drop_seq`（P2-4）。星级仓库存取先查本档 `flags._codexCrownKnown`（`_known_in_save`，西游再兜底外部账本），本档存出取回保原层数、绝不误拦西游自持件（P1-1／P2-1）；同启封档若已持同 UID 头顶则取出时重签新 UID 保留各自层数，卖出互不连累（P2-3）；提示语改为 `这件"头顶"与当前存档不相容，暂留仓库`（P3-1）；`TIANQI_LOCAL` 注释补记关回 `false` 后外部重放会覆盖新成长（P3-3）。
- 启封云裳订单本地化（T903-1＋复核返修）：`XYunshangOrders.TIANQI_LOCAL := true` 守卫启封档完全不读写 `yunshang_orders_v1.ksv`，订单／流水／进阶／碎片／天衣归属／订单序号 `orderSeq` 与已领订单号 `claimed` 记入本档 `flags.tianqi.yunshang`（已登记 `tianqi_save.gd`）；开工选件与 `_yunUid` 由 `orb_seed`＋`orderSeq` 确定性派生，读档重开结果一致、换新单才变（P2-1）；`find_uid` 同时覆盖背包、装备与方桌仓库；备份档经星级仓库取出同号件后再领本档未领订单时换新 UID 照常发、不吞单（P3-1）；已结清流水在重放后即刻裁空防存档膨胀（P3-3）。**旧启封测试档没领的订单会丢**（已领天衣、进阶、天丝、方桌与星级仓库件均保留，按启封无老玩家档口径可接受）。
- 跨存档全局变量分档隔离（T903-2）：`XGlobalVars.SPLIT_TIANQI := true` 拆分西游 `global.ksv` 与启封 `global_tianqi.ksv`（`XSaveSeal.STEMS` 新增 `"global_tianqi"`），`XState.new_game_blank(is_tianqi := false)` 与 `set_switch`/`set_variable` 传递模式上下文；西游与启封互不带入、启封内部仍共用 `global_tianqi.ksv`、西游文件／键／行为零变化；手动改名混用全局文件不额外拦截，已写入 `xglobal_vars.gd` 注释（P3-2）。核实启封内变量 900 可在 30 层玉皇大帝拿（开局置 `v14=1`），899 因教派移除（缺 `Switch 2302`）拿不到、1476 因无洪荒难度拿不到、1000/2281 全库未启用（未新增获取途径）。
- 清理公开仓报告（T903-3）：删除误入公开游戏仓的 `协作交接/核查报告/T901_复现.md`（PM 已拷贝至私密仓）以及不再单独合并的 `00_项目管理/交付/luiluu_t901.md`。
- 旧测试按新口径调整清单（西游分支与 `xiyou_demon_crown` 一字未改）：
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t745_crown.gd:448-459`（启封跨档孤儿件场景适配纯本档）与 `911-922`（西游件对启封档跨篇章隔离，断言留在仓库并报 `STAR_MODE_BLOCK_TEXT`）；
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_demon_crown_floor.gd`（启封 19 层掉率与保底改查本档 `flags.tianqi.crown`）；
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_warehouse_crown.gd`（启封方桌仓库对照改按本档成长断言，西游半场零改动）；
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t829_yunshang_dup_uid.gd`（`p2_1_tq`／`p2_1_tq_k1` 启封未存档读档断言改为完整回滚至进阶前；`p2_2_tq_wh` 改往本档 `flags.tianqi.yunshang.journal` 注入移除记录，恢复基线 124/124 且零 `SCRIPT ERROR`；西游半场零改动）；
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_yunshang_affix.gd`（4 条启封词条与未存档读档断言适配纯本档＋场景 C 适配已结清流水裁剪，新增 `_affix_sig` 归一化 JSON 浮/整比对，保持 149/149 且零 `SCRIPT ERROR`）；
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_star_warehouse.gd:149`（`_setup_ui()` 按 `T901_复核.md` 固定 `s.random_master = "6fcd2edebff74777"`，消除学徒斗篷约 6% 偶发金色文字导致 95/99）。
- 新增专项与实测（全部 17 场均核对断言总数且零 `SCRIPT ERROR`）：`xiyou_t901_tianqi_crown` 97/97（含 20000 次样本掉率 3.1700%、33 场保底及 P1-1～P3-1＋P2-4 回归）、`xiyou_t903_tianqi_yunshang_global` 60/60（含 P2-1/P3-1/P3-3 回归）；对照回归 `xiyou_t829_yunshang_dup_uid` 124/124、`xiyou_tianqi_yunshang_affix` 149/149、`xiyou_star_warehouse` 连续 5 遍全 99/99、`xiyou_demon_crown` 106/106、`xiyou_t745_crown` 183/183、`xiyou_warehouse_crown` 120/120、`xiyou_demon_crown_floor` 117/117、`xiyou_demon_crown_compact` 48/48、`xiyou_yunshang` 1675/1675、`xiyou_yunshang_shop` 458/458、`xiyou_yunshang_gear_load` 148/148、`xiyou_yunshang_wraps` 214/214、`xiyou_global_vars` 17/17、`xiyou_save_seal` 127/127、`xiyou_tianqi_save` 82/82；`天启篇存档登记.py`、`发行空壳.py check`、`语法检查.py` 均退出码 0。

## 交接板

- 下一步：由 cc 复核 `luiluu/t903`（一并核 T901 返修＋T903），核过后并入 `main`；玩家可见提示语 `这件"头顶"与当前存档不相容，暂留仓库` 待文字审确认。
- 用户试玩说明：启封备份档不再互相串「头顶」与云裳订单，西游档与启封档的跨存档全局变量（如玉皇大帝 900）各自独立互不污染；启封里 899（代天巡狩）因教派已删当前无获取途径（未擅自新增，按需另立卡决定）。
- 需要用户决定：无（启封是否要给 899 另开获取途径若需要可由策划另行立卡）。

## 进度账

- 启封隔离修复（T901 头顶＋T903 云裳与全局变量）：0% → 100%，两套外部账本均完成启封纯本档化、全局变量完成双文件隔离，17 场专项及静态检查全过。

## 可优化（流程／工具／效率）

- 已做：`03_再刷重制_Godot/01_Godot工程/tests/xiyou_star_warehouse.gd:149` 的 `_setup_ui()` 按 `T901_复核.md` 固定 `s.random_master = "6fcd2edebff74777"`，彻底消除学徒斗篷约 6% 偶发滚出金色文字 `#ffd65a` 导致 95/99 的测试抖动（删该行即可回退）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDemonCrown.TIANQI_LOCAL` 及 `XDemonCrown`（`profile`/`begin`/`end_battle`/`after_load`/`star_withdraw_error`/`on_star_deposit`/`on_star_withdraw` 等） | 799 处（`git grep -nE 'XDemonCrown\.' -- '*.gd'`） | 调用方 799 处逐处核对：全部新分支均由 `TIANQI_LOCAL and XTianqi.active(s)` 守卫；西游档仅在星级仓库 `star_withdraw_error` 多一层先查本档 `_codexCrownKnown`＋外部账本（命中即直接放行）再拦截带启封标记异档件的跨篇章保护，普通西游头顶存取与原版 100% 一致（`xiyou_demon_crown` 106/106、`xiyou_t745_crown` 183/183、`xiyou_warehouse_crown` 120/120 全绿）。 |
| `XYunshangOrders.TIANQI_LOCAL` 及 `XYunshangOrders`（`profile`/`find_uid`/`replay`/`transaction`/`_optional`/`order`/`after_load`/`claim`/`end_turn`/`end_battle`/`migrate_tianqi_ledger`） | 348 处（`git grep -nE 'XYunshangOrders\.' -- '*.gd'`） | 调用方 348 处逐处核对：所有启封纯本档逻辑均由 `_tq_local(s)`（`TIANQI_LOCAL and XTianqi.active(s)`）守卫；西游档调用全部走原路径，外部账本 `yunshang_orders_v1` 读写、回放与报错口径零变化（`xiyou_yunshang` 1675/1675、`xiyou_yunshang_shop` 458/458、`xiyou_yunshang_gear_load` 148/148、`xiyou_yunshang_wraps` 214/214、`xiyou_t829_yunshang_dup_uid` 123/123 全绿）。 |
| `XGlobalVars.SPLIT_TIANQI` 及 `XGlobalVars`（`path`/`ensure_loaded`/`stored`/`on_switch`/`on_variable`/`apply`/`_save`） | 45 处（`git grep -nE 'XGlobalVars\.' -- '*.gd'`） | 调用方 45 处逐处核对：所有新增参数（`is_tq := false`、`force_tianqi := false`、`s = null`）均带向后兼容默认值；西游状态 `is_tianqi_state` 恒为 `false`，读写 `global.ksv` 文件名、键结构与覆盖时机与原版完全一致（`xiyou_global_vars` 17/17、`xiyou_save_seal` 127/127 全绿）。 |
| `XState.new_game_blank`（新增默认参数 `is_tianqi := false`）与 `set_switch`／`set_variable` | 482 处（`git grep -nE '[^[:alnum:]_]new_game_blank[[:space:]]*\(' -- '*.gd'`） | 调用方 482 处逐处核对：新增可选参数 `is_tianqi := false`，生产代码中仅 `modes/xiyou/core/tianqi.gd:461` 传 `true`，其余 `modes/xiyou/entry.gd:815` 及 480 处测试零参数调用均默认 `false`（西游口径），无任何破坏性影响。 |
| `XTianqiSave`（`SECTIONS`/`WIRED`/`_fill` 新增 `crown`、`yunshang` 分区） | 207 处（`git grep -nE 'XTianqiSave\.' -- '*.gd'`） | 调用方 207 处逐处核对：仅向启封档 `flags.tianqi` 增量登记两个新分区并补默认结构，不动既有分区与西游档（`xiyou_tianqi_save` 82/82、`天启篇存档登记.py` 退出码 0）。 |
| `XSaveSeal.STEMS`（新增 `"global_tianqi"`） | 2 处（`git grep -nE 'STEMS' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/save_seal.gd' '03_再刷重制_Godot/01_Godot工程/tests/*.gd'`） | 调用方 2 处逐处核对：仅把 `global_tianqi.json` 纳入 `.ksv` 封存白名单，不动既有 `global`、`save_auto` 等 5 个 stem（`xiyou_save_seal` 127/127 全绿）。 |

## 本分支提交

- `63bedc5ce` T901 启封头顶本地化与星级仓库隔离初版（自 `luiluu/t901` 切出）
- `18e598982` 合并 `main`（`9208882cd`）
- `4cc458e86` T903 启封云裳订单纯本档化、跨存档全局变量隔离、T901 复核第一轮返修与公开仓报告清理
- 本次提交（复核第二轮增量返修）：T903 P1-1/P2-1/P3-1/P3-2/P3-3、T901 P2-4 去掉头顶掉落种子敌群号、`xiyou_star_warehouse` 固定种子与交付单补注
