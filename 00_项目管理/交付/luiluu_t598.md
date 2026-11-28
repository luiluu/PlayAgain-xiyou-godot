# 交付：luiluu/t598

- 车道／工作者：T598 法宝浸染 J2 接线（cc，claude-opus-5-5＋medium，P8）
- 依赖：叠在 J1（luiluu/t597 `c7b844ab0`，规则核心 `971f0731e`）上；J1 还在等小o 换家核，**总装先合 t597 再合本分支**；J1 核出 P1 时本单一起改。
- 状态：可合并

## 变更记录草稿

## 2026-11-28 【cc·T598·未经审查】天启篇法宝浸染 J2：本命接线（dev.待定）

- 依据：事项 96 设计稿 `天启篇_法宝浸染_v0.5.md` 定稿（luiluu/fabao-jinran `574c078de`）3.2、4.1、4.5、4.6、第十节、第十四节 J2 行；本命表依据 J0 实核表（luiluu/t596 `a9133cbda`）；艾坤、西西卡、小明按 D300。只管启封；西游档零改动（`XTianqi.active` 守卫走 `XTianqiJinran.on`，专项 `4_xiyou_off`）。开关 `XTianqiJinran.ENABLED` 仍**默认关**，玩家现在看不到任何变化。
- `ensure_bound(s, 角色号, at_join)`（`core/tianqi_jinran.gd` 新增 J2 段）照稿 3.2 第 1～5 步：已有本命（背包、身上、仓库都算）→ 入队时没穿就穿上；没有 → ① 身上合法件 ② 背包合法件（等级高先、同级实例号小先）原地激活 ③ 都没有照表生成（来源键 `jinran|角色号`，存档派生）；穿不上登记重试名单（只在内存）。
- 四个调用点：
  - `XState.add_actor` 末尾（`enforce_party`、`XWeakChallenge.check` 之后，只对这次新入队的人）→ `after_join`；`XTianqi._gifting` 为真（模块 `recruit()` 的内层入队）只记「稍后绑」。
  - `XTianqi.on_join` 末尾 → `bind_later`（模块发货换装完才绑，屠苏／璇绑的就是身上那件遗物）。
  - `XTianqi.wear_left` 末尾 → `retry_wear`（按 bound 实例号重试；原来的提前 return 改成 if 块，原逻辑不变）。
  - `XTianqiSave.after_load` → `after_load`（队里每人 `at_join=false`：只激活不换装，幂等；开关关着不动）。`jinran` 分区进 `WIRED`，`_fill` 补 `bound`／`got` 缺键（只补不改）。
- 本命表 `jinran.json` 的 `benming`：154 人（三档候选 153＋五条悟；女儿国王 141、胡桃 161 停用不列），逐人对 J0。字段：`base` 底本、`up` 强化件（狗逍遥、茉蕾、命运编织者、奈叶：换上强化件后下一次 `ensure_bound` 整份 `move_to`）、`forms` 饿狼原地形态、`pick` 自选候选、`side` 副件、`special: gojo`。
  - D300 艾坤：`pick` 12 件，入队不自动生成，`pick_options`／`pick` 给 J5 界面调；身上已穿合法件的照第 2 步①直接激活。
  - D300 西西卡：本命 1905 亲热天堂；1906 带土的面具是 `side`，第一次绑时没有就给一件并穿上，不是本命（能卖、不带 `jinran`），重复入队不再给。
  - D300 小明：`pick` 9 件，选一件当本命；其余照原版可换穿，流派效果（CEV1562／1563 读身上穿什么）不动。
  - 裴钱 79、朵莉亚 96、唐三 105 照稿 4.5 平行选择也是 `pick`。
- `XTianqiGear.fabao_param` 取系数一处：本命（带 `jinran`、开关开）系数＝原品质百分数×品阶倍率÷100 向下取整（4.1 C 案）；异痕＝原值，非本命、开关关不变。眼罩不是 Magic Weapon，`magic_param` 不进 `fabao_param`，品阶系数对它天然不适用。
- 本命锁：`XFabaoFeed.reason` 加「本命不能喂入」（预览和实际同走，主要拦眼罩）；卖：`XItemMarks.can_sell`、`sell`（兜底不给钱）、`sellable_gear`（一键／挂机卖出）、`XSafeSell.reason`（返回「本命」）。本命锁不写玩家锁字段，开关关时解除、玩家出售锁照旧。
- `03_转换工具/天启篇数据校验.py`：`benming` 规则（字段白名单、`base`／`pick` 二选一、一个底本只归一个人、有转换产物时底本须是这个人的专属法宝，眼罩除外）。
- 专项 `tests/tianqi_jinran_bind.tscn` 40 项。

## 验收（卡上 9 条）

| # | 验收 | 结果 | 专项块 |
| --- | --- | --- | --- |
| 1 | 3.2 最小验收全过 | ✓ | `mv_lineup` 首次开局阵容；`mv_draw_nogift` 通关招募／无赠品；`mv_horn_gift` 号角赠品（84）；`mv_native` 原装（92）；`mv_modules_13`；`mv_module_prebag` 模块发货前背包已有未穿合法件；`mv_gojo_bound`／`mv_gojo_no_feed`（预览、实际都拦）／`mv_gojo_feed_off`；`mv_old_worn`／`_bag`／`_multi`（挑等级高那件）／`_none`／`_preoff`；`mv_old_idempotent`（迁移重跑逐字同）；`mv_reload_same`；`mv_rejoin`（穿回原实例）；`mv_off_stays_off`（脱下后读档不换回）；`mv_switch_lock_on`／`_off`／`_on_again`；`mv_upgrade_move`／`_reload` |
| 2 | 屠苏、璇单列 | ✓ | `mv_tusu`、`mv_xuan`：绑的是身上那件遗物、背包没多出同名件、名下恰一件 |
| 3 | 通用法宝 | ✓ | `3_generic_fabao`：无 `req_actors` 的法宝开关开／关能卖、安全出售、底子、喂入判断逐字同 |
| 4 | 西游档回归 | ✓ | `4_xiyou_off`（入队不绑、不写 flags、不锁）＋云端选测（见「验证」） |
| 5 | J0 逐人对齐 | ✓ | `5_all_roster_bound`：154 人各开新档单独入队，固定底本的都恰一件、穿着、没多生成；自选五人等玩家选、没生成（`5_pick_five`）。另用脚本把 `benming` 和 J0 表逐行比：固定底本全同，差别只有五个「选一」行和两名停用人 |
| 6 | 按实际 154 人落表 | ✓ | `6_table_is_roster`：表键＝现开放名册（三档候选去停用＋五条悟）＝154 |
| 7 | D300 艾坤 12 选 1 | ✓ | `7_aikun_pick`（入队不给、12 个选项、选后定死、再选报错）、`7_aikun_reload` |
| 8 | D300 西西卡 | ✓ | `8_xixika`（本命 1905、面具 1906 穿着、不是本命）、`8_xixika_rejoin_no_extra` |
| 9 | D300 小明 | ✓ | `9_xiaoming`（选 4991 当本命、换穿 4992 后读档照旧、4992 不是本命能卖） |

另：`coef_c_tier1_same`／`coef_c_tier4`／`coef_c_off`（C 案系数）、`off_no_bind`（开关关入队不绑、读档不动）、`save_wired`。

改坏验证：把 `after_join` 的 `_gifting` 稍后绑去掉 → `5_all_roster_bound`、`mv_tusu`、`mv_xuan` 不过（背包多出同名件，37/40）；还原后 40/40。

## 验证

- 本机：`并行测试.py tianqi_jinran_bind tianqi_jinran` 2/2 通过（40/40、46/46；日志首行 `XTestMode enabled=false unlocked=false`，专项里把测试模式按关着测）。
- `语法检查.py` 0 问题；`天启篇数据校验.py` 全部通过；`天启篇存档登记.py` 通过。
- 云端选测：第一次 46165841693（提交 446c8b1c6）757 场景挂 1 个 `xiyou_tianqi_deck_phys_amp`（`p3_conv_plus_orig_phys` 伤害读成 0，首跑和重跑都挂；本机直跑 7 次都 25/25）。上传时提示「上次 --补齐 没刷新」，跑 `新建工作树.sh --补齐` 按本分支重跑转换器后快照变了（4aded69a0→6a8b6fc43），重推第二次 **46168469231（提交 dc5bba705）757 场景、16 片全过**。我猜是合 main 后转换产物旧了，没再细查。

## 没做／偏离

- **越界两个文件**（派单「卖／丢拦本命」要求，但独占文件里没列）：`core/item_marks.gd`（`can_sell`、`sell`、`sellable_gear` 各一条）、`core/safe_sell.gd`（`reason` 一条）。都是只加一条本命判断，开关关时 `is_benming` 恒假，行为不变。
- 「丢」：工程里没有玩家丢弃装备的入口，没加。会吃掉装备的另有异化分解（`XAlienation.dismantle`／`XTianqiAlienGear.dismantle`，只认带异化标记的件）、七印分解（只认七印生成件）：本命是赠品／生成件，不带这两种标记；**没核**异化掉落的专属法宝被激活成本命后能不能被分解，留给 J5 一起看。
- 艾坤等五个自选人在 J5 界面接上 `pick` 之前没有本命（开关关着，不影响玩家）。
- 强化换件按 J0：原版四人都是另发一件、玩家自己换上，所以在换上强化件之后的下一次 `ensure_bound`（入队、读档）搬字段，不是换装当场搬。

## 优化登记草稿

无

（不新增开关，沿用 J1 登记的 `XTianqiJinran.ENABLED`，默认关。）

## 交接板

- 下一步：J3（器灵）、J4（异源）、J5（界面，含五个自选人的 `pick` 入口）。
- 用户试玩说明：无（开关默认关）。
- 需要用户决定：无。

## 进度账

- 天启篇·启封 法宝浸染：J1 规则核心 → J2 接线完成（开关关）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（交付自检粗数，含同名别类） | 逐处结论 |
| --- | --- | --- |
| `XState.add_actor` 末尾 | 586 处（`git grep -n 'add_actor(' -- '*.gd'`，多数是测试） | 只在这次新入队且入成了才调 `after_join`，开关关／西游档直接返回 |
| `XTianqi.on_join`、`wear_left` 末尾 | 各 3 处（`_add_actor`；`take_draw` 等入队后） | 末尾各加一行；`wear_left` 的提前 return 改 if 块，等价 |
| `XTianqiGear.fabao_param` | 13 处（游戏里只有 `actor.gd` `magic_param` 1 处，其余测试） | 只在开关开且件上有 `jinran` 时改系数 |
| `XFabaoFeed.reason`（56 处，与 `XSafeSell.reason` 同名合计） | 预览和实际喂入 | 多一条拦截，开关关恒不拦 |
| `XItemMarks.can_sell` 18／`sell` 17／`sellable_gear` 11、`XSafeSell.reason` | 商店、一键出售、挂机卖出、安全出售 | 同上 |
| `XTianqiSave.WIRED`／`after_load` 39／`_fill` 12 | 门面读档、新开档 | `jinran` 进 WIRED，读档补默认；`after_load` 开关关不动 |

## 本分支提交

- 42395709f WIP: T598 J2 接线（前一会话中断现场）
- a326fd5b7 合并 github/main
- 446c8b1c6 T598 法宝浸染 J2 接线（含专项 .uid）
- dc5bba705、91d69b50f 交付单

可合并
