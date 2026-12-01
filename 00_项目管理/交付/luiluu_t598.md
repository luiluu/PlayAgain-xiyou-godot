# 交付：luiluu/t598

- 车道／工作者：T598 法宝浸染 J2 接线（原执行 cc，claude-opus-5-5＋medium，P8；本次返修小A，Neon＋high，P8）
- 依赖：已合入含 J1 返修（`7822f046c` / `dev.987`）的 `main`（`0c25a16f4`，合并提交 `ccd448433`）。
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【小A·T598·未经审查】天启篇法宝浸染 J2：本命接线与换家核返修（dev.待定）

- 依据：事项 96 设计稿 `天启篇_法宝浸染_v0.5.md` 定稿（luiluu/fabao-jinran `574c078de`）3.2、4.1、4.5、4.6、第十节、第十四节 J2 行；本命表依据 J0 实核表（luiluu/t596 `a9133cbda`）；艾坤、西西卡、小明按 D300；小o 换家核首轮（P1×1、P2×4、P3×1）及 R2 复核（P1-1、P2-1）。只管启封；西游档零改动（`XTianqi.active` 守卫走 `XTianqiJinran.on`，专项 `4_xiyou_off`）。开关 `XTianqiJinran.ENABLED`（O-705）仍**默认关**，玩家现在看不到任何变化。
- `ensure_bound(s, 角色号, at_join)`（`core/tianqi_jinran.gd` 新增 J2 段）照稿 3.2 第 1～5 步：已有本命（背包、身上、普通方桌仓库都算；激活／搬迁同时将同档持久身份 `tq_seed_id` 记入 `flags.tianqi.jinran.bound_seeds`，关开关经星级仓库重编号后再开开关读档或查询时按持久身份恢复原绑定，跨档因 `tq_seed_id` 不同不误认）→ 入队时没穿就穿上；自选行（`pick`）未绑定时无论身上或背包是否已有合法旧件，一律先进入待选择态（`pick_options` 返回完整候选，`pick` 优先原地绑定所选且已穿实例，再查背包候选，最后生成）；非自选角色按 ① 身上合法件 ② 背包合法件（等级高先、同级实例号小先）原地激活 ③ 都没有照表生成（来源键 `jinran|角色号`，存档派生）；穿不上登记重试名单（只在内存）。
- 四个调用点＋换装完成钩子：
  - `XState.add_actor` 末尾（`enforce_party`、`XWeakChallenge.check` 之后，只对这次新入队的人）→ `after_join`；`XTianqi._gifting` 为真（模块 `recruit()` 的内层入队）只记「稍后绑」。
  - `XTianqi.on_join` 末尾 → `bind_later`（模块发货换装完才绑，屠苏／璇绑的就是身上那件遗物）。
  - `XTianqi.wear_left` 末尾 → `retry_wear`（按 bound 实例号重试；原来的提前 return 改成 if 块，原逻辑不变）。
  - `XTianqiSave.after_load` → `after_load`（先按持久身份修复所有已绑角色的失联绑定，再对队里每人 `at_join=false` 只激活不换装，幂等；开关关着不动）。`jinran` 分区进 `WIRED`，`_migrate` 对 `jinran` 在读形状、补缺键和记版本之前先按 `XTianqiJinran.on(s)` 守卫，开关关时对已有未登记版本分区亦零写入。
  - `XEquipment.change` 末尾 → `XTianqiJinran.on_equip_changed(s, a, slot)`：启封开开关时，对四组表内基础件（含存于普通方桌仓库的原件）→对应强化件从最终生效装备取实例，在成功换装的同一调用内执行 `move_to` 搬走完整 `jinran`、清旧件字段、同步更新 `bound` 与 `bound_seeds` 并 `XActor.read_touch()`；旧档 `ensure_bound` 仓库分支与 `_sync_up` 同步走同一搬迁源恢复路径。
- 本命表 `jinran.json` 的 `benming`：154 人（三档候选 153＋五条悟；女儿国王 141、胡桃 161 停用不列），逐人对 J0。字段：`base` 底本、`up` 强化件（狗逍遥、茉蕾、命运编织者、奈叶）、`forms` 饿狼原地形态、`pick` 自选候选、`side` 副件、`special: gojo`。
  - D300 艾坤：`pick` 12 件，首次自选前不论身上／背包是否已有合法旧件均等玩家选，`pick_options`／`pick` 给 J5 界面调；确认后优先原地绑定所选已穿件。
  - D300 西西卡：本命 1905 亲热天堂；1906 带土的面具是 `side`，一次性发放独立于本命是否刚生成（按需记在 `flags.tianqi.jinran.side_got`）：正常首招并穿，旧档迁移补进背包保留玩家旧装备，已有普通副件复用，卖出或重入队不重复发。
  - D300 小明：`pick` 9 件，首次自选同样不因旧档已穿而绕过；选定一件当本命后，其余八件照原版可换穿，流派效果（CEV1562／1563 读身上穿什么）不动。
  - 裴钱 79、朵莉亚 96、唐三 105 照稿 4.5 平行选择也是 `pick`。
- `XTianqiGear.fabao_param` 取系数一处：本命（带 `jinran`、开关开）系数＝原品质百分数×品阶倍率÷100 向下取整（4.1 C 案）；异痕＝原值，非本命、开关关不变。眼罩不是 Magic Weapon，`magic_param` 不进 `fabao_param`，品阶系数对它天然不适用。
- 本命锁：`XFabaoFeed.reason` 加「本命不能喂入」（预览和实际同走，主要拦眼罩）；卖：`XItemMarks.can_sell`、`sell`（兜底不给钱）、`sellable_gear`（一键／挂机卖出）、`XSafeSell.reason`（返回「本命」）；跨存档星级仓库：`XStarWarehouse.carried_gear` 不列本命、`deposit_gear` 返回「不可存放」（沿用原版已有字串），普通方桌仓库照旧保号存取。本命锁不写玩家锁字段，开关关时解除、玩家出售锁照旧。
- `03_转换工具/天启篇数据校验.py`：`benming` 规则（字段白名单、`base`／`pick` 二选一、一个底本只归一个人、有转换产物时底本须是这个人的专属法宝，眼罩除外）。
- 专项：`tests/tianqi_jinran_bind.tscn` 58/58、`tests/tianqi_jinran.tscn` 51/51、`tests/xiyou_star_warehouse.tscn` 99/99。

## 核查返修回应（小o 换家核首轮 P1×1、P2×4、P3×1 及 R2 复核 P1-1、P2-1）

| 编号 | 改法与落点 | 回归验证 |
| --- | --- | --- |
| **P1-1（含 R2）** | `modes/xiyou/core/star_warehouse.gd`：`carried_gear` 在 `XTianqiJinran.on(XState.current)` 时过滤本命；`deposit_gear` 新增 `XTianqiJinran.is_benming(s, rec)` 拦截并返回原版字串「不可存放」；关闭时与西游档保留原行为。`modes/xiyou/core/tianqi_jinran.gd`：`activate`／`move_to` 将同档持久身份 `tq_seed_id`（`XTianqiSave.GEAR_KEYS` 登记、`copy=false`、星级仓库重编号不改）记入 `flags.tianqi.jinran.bound_seeds`；`after_load` 先跑 `_reconcile_bounds` 修复所有已绑角色失联绑定，`_bound_alive`、`bound_item`、`is_benming` 在原 `instanceId` 失联（且不在普通方桌仓库）时按 `bound_seeds` 校验合法底本与防串绑找回原件；跨档装备因 `tq_seed_id` 不同不误认。 | `mv_star_wh_block_benming`、`mv_ph_wh_keeps_benming`、`mv_star_wh_off_normal`、`mv_star_wh_xiyou_normal`、R2 新增 `mv_star_wh_off_roundtrip_rebind`（四阶带待选→关开关星级仓库存→取重编号→`XSave.save`→开开关→`XSave.load_slot`：只留原本命、无新生成、品阶／待选／本命锁原样且可继续 `choose`）、`mv_star_wh_cross_save_no_steal`（跨档四阶紫电经星级仓库带入不被误认）、`xiyou_star_warehouse.tscn` 99/99 |
| **P2-1（含 R2）** | `modes/xiyou/core/equipment.gd`：`XEquipment.change` 末尾调 `XTianqiJinran.on_equip_changed(s, a, slot)`；`modes/xiyou/core/tianqi_jinran.gd`：新增 `_find_warehouse_by_iid` 与 `_bound_source`，使 `on_equip_changed`、`_sync_up`、`move_to` 均支持从普通方桌仓库取出已核实的旧基础件原件作为搬迁源，在成功换装当场搬走完整 `jinran`、清除仓库旧件字段、更新 `bound` 与 `bound_seeds` 并 `XActor.read_touch()`；`ensure_bound` 仓库分支亦先跑 `_sync_up` 恢复读档搬迁。 | `mv_upgrade_move`、`mv_upgrade_repeat`、`mv_upgrade_reload`、`mv_upgrade_fail_no_move`、`mv_upgrade_all_four`、R2 新增 `mv_upgrade_from_ph_wh`（四阶紫电存普通方桌仓库→穿紫电·极当场搬迁并清仓库旧件→`XSave.save/load_slot` 稳定且取出旧件非本命）、`mv_upgrade_from_ph_wh_reload`（旧基础件在方桌仓库，关开关穿强化→保存→开开关读档恢复搬迁） |
| **P2-2** | `modes/xiyou/core/tianqi_save.gd`：`_migrate` 新增 `"jinran"` 分支，在读取形状、`_fill` 补缺键与 `set_version` 之前先按 `XTianqiJinran.on(s)` 守卫。（R2 已通过） | `off_no_bind`、`off_facade_no_write` |
| **P2-3** | `modes/xiyou/core/tianqi_jinran.gd`：未绑定 `pick` 行在 `ensure_bound` 直接进待选态，`pick_options` 去掉 `_worn_legal` 排斥；`pick` 改为优先原地绑定身上已穿的所选底本实例（`_worn_legal(s, actor_id, [base])`），次选背包候选，最后生成。（R2 已通过） | `7_aikun_old_worn_pick_worn`、`7_aikun_old_worn_pick_bag`、`9_xiaoming_old_worn_pick` |
| **P2-4** | `modes/xiyou/core/tianqi_jinran.gd`：`_ensure_side` 独立于本命是否刚生成，按需记发放进 `flags.tianqi.jinran.side_got`；新招并穿，旧档迁移补进背包保留玩家旧装备，已有普通副件复用，卖出／重入队不重复发。（R2 已通过） | `8_xixika`、`8_xixika_rejoin_no_extra`、`8_xixika_sold_no_regive`、`8_xixika_old_migrate`、`8_xixika_reuse_side` |
| **P3-1** | `tests/tianqi_jinran.gd`：`off_book_no_write` 先设 `J.ENABLED = false` 再建干净启封夹具 `clean_tq := _state()`，在调 `J.book(clean_tq)` 前后比对 `flags.tianqi` 及 `v` 表；保留已有待选存档 `s` 验开关往返。（R2 已通过） | `tianqi_jinran.tscn` 51/51 全过（含 `off`、`off_book_no_write`、`on_again`） |

## 验收（卡上 9 条）

| # | 验收 | 结果 | 专项块 |
| --- | --- | --- | --- |
| 1 | 3.2 最小验收全过 | ✓ | `mv_lineup`、`mv_draw_nogift`、`mv_horn_gift`、`mv_native`、`mv_modules_13`、`mv_module_prebag`、`mv_gojo_bound`／`mv_gojo_no_feed`／`mv_gojo_feed_off`、`mv_old_worn`／`_bag`／`_multi`／`_none`／`_preoff`、`mv_old_idempotent`、`mv_reload_same`、`mv_rejoin`、`mv_off_stays_off`、`mv_switch_lock_on`／`_off`／`_on_again`、`mv_upgrade_move`／`_repeat`／`_reload`／`_fail_no_move`／`_all_four`／`mv_upgrade_from_ph_wh`／`mv_upgrade_from_ph_wh_reload`、`mv_star_wh_block_benming`／`mv_ph_wh_keeps_benming`／`mv_star_wh_off_normal`／`mv_star_wh_off_roundtrip_rebind`／`mv_star_wh_cross_save_no_steal`／`mv_star_wh_xiyou_normal`、`off_no_bind`／`off_facade_no_write` |
| 2 | 屠苏、璇单列 | ✓ | `mv_tusu`、`mv_xuan`：绑的是身上那件遗物、背包没多出同名件、名下恰一件 |
| 3 | 通用法宝 | ✓ | `3_generic_fabao`：无 `req_actors` 的法宝开关开／关能卖、安全出售、底子、喂入判断逐字同 |
| 4 | 西游档回归 | ✓ | `4_xiyou_off`、`mv_star_wh_xiyou_normal`、`xiyou_star_warehouse.tscn` 99/99＋云端选测（见「验证」） |
| 5 | J0 逐人对齐 | ✓ | `5_all_roster_bound`、`5_pick_five`：154 人逐人首招对齐 J0，固定底本、强化、原地形态、自选、眼罩及副件一致 |
| 6 | 按实际 154 人落表 | ✓ | `6_table_is_roster`：表键＝现开放名册（三档候选去停用＋五条悟）＝154 |
| 7 | D300 艾坤 12 选 1 | ✓ | `7_aikun_pick`、`7_aikun_reload`、`7_aikun_old_worn_pick_worn`、`7_aikun_old_worn_pick_bag` |
| 8 | D300 西西卡 | ✓ | `8_xixika`、`8_xixika_rejoin_no_extra`、`8_xixika_sold_no_regive`、`8_xixika_old_migrate`、`8_xixika_reuse_side` |
| 9 | D300 小明 | ✓ | `9_xiaoming`（选 4991 后其余八件 4992～4999 逐件可换穿，本命不变、读档保持）、`9_xiaoming_old_worn_pick` |

另：`coef_c_tier1_same`／`coef_c_tier4`／`coef_c_off`（C 案系数）、`save_wired`。

## 验证

- 本机前台单跑（R3 返修后，均带 `--headless --audio-driver Dummy`、隔离用户目录）：
  - `tests/tianqi_jinran.tscn`：51/51 通过
  - `tests/tianqi_jinran_bind.tscn`：58/58 通过（日志首行 `XTestMode enabled=false unlocked=false`；含先写夹具复现 P1-1／P2-1 失败 54/58，修后 58/58 全过）
  - `tests/xiyou_star_warehouse.tscn`：99/99 通过
  - R3 关联回归本机复跑：`xiyou_warehouse.tscn` 32/32、`xiyou_equipment.tscn` 1254/1254、`xiyou_tianqi_save.tscn` 82/82、`xiyou_tianqi_seed_fix.tscn` 77/77、`xiyou_tianqi_random.tscn` 75/75、`xiyou_item_marks.tscn` 136/136、`xiyou_fabao_rework.tscn` 113/113、`xiyou_tianqi_opening.tscn` 70/70、`xiyou_warehouse_crown.tscn` 153/153、`xiyou_save_slim.tscn` 126/126、`xiyou_gojo.tscn` 96/96、`xiyou_tusu.tscn` 327/327、`xiyou_shop_multi_sell.tscn` 95/95、`xiyou_tianqi_equip_roundtrip.tscn` 7/7、`xiyou_tianqi_element_fabaos.tscn` 32/32、`xiyou_fabao_99_scale.tscn` 113/113、`xiyou_fabao_card_t588.tscn` 130/130、`xiyou_tianqi_qiyin_equip.tscn` 105/105、`xiyou_tianqi_zhengdao_wipe.tscn` 87/87、`xiyou_alien_hide.tscn` 77/77（全部通过）
- 静态与工具检查（R3 返修后）：
  - `语法检查.py`：1302 个 `.gd`，0 问题
  - `随机守卫.py`：95 个天启篇脚本没有未注明的全局随机
  - `天启篇数据校验.py`：全部通过；`测试天启篇数据校验.py`：179/179 通过
  - `天启篇存档登记.py`：全部已登记
  - `发行空壳.py check`：退出码 0（92 个脚本，902 个函数都有）
- 云端选测：
  - 本轮 R3：**46630695879**（提交 `b877396d44`，基准 `09e8a6f89e`）**6 个场景、1 片全过**（最长一片 7.4 分钟，https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46630695879 ）
  - 承接上轮：**46622913952**（提交 `15e79d668`，基准 `0c25a16f4`）**759 个场景、11 片全过**（最长一片 17.1 分钟，https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46622913952 ）

## 没做／偏离

- **越界四个文件**（原卡独占文件未列，均按需求或核查改法必要修改，且开关关／西游档零改动）：
  - `modes/xiyou/core/item_marks.gd`（`can_sell`、`sell`、`sellable_gear` 各一条本命锁）
  - `modes/xiyou/core/safe_sell.gd`（`reason` 一条本命锁）
  - `modes/xiyou/core/star_warehouse.gd`（P1-1：`carried_gear` 与 `deposit_gear` 拦本命）
  - `modes/xiyou/core/equipment.gd`（P2-1：`change` 末尾加 `XTianqiJinran.on_equip_changed`）
- 「丢」：工程里没有玩家丢弃装备的入口，没加。异化／七印分解与异化掉落专属法宝的交互留待 J5 一并核。
- 艾坤等五个自选人在 J5 界面接上 `pick` 之前处于待选态（开关默认关，不影响玩家）。
- 玩家可见文字：本轮返修未新增玩家可见字串（星级仓库沿用原版已有「不可存放」）；此前 J2 新增的本命锁提示（「本命不能喂入」「本命」「现在不能选」）照流程待文字审。

## 优化登记草稿

无

（不新增开关，沿用 J1 已登记的 O-705 `XTianqiJinran.ENABLED`，默认关。）

## 交接板

- 下一步：J3（器灵）、J4（异源）、J5（界面，含五个自选人的 `pick` 入口）。
- 用户试玩说明：无（开关默认关）。
- 需要用户决定：无。

## 进度账

- 天启篇·启封 法宝浸染：J1 规则核心（dev.987）→ J2 接线与换家核返修完成（开关关）。

## 可优化（流程／工具／效率）

无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XState.add_actor` 末尾 | 588 处（`git grep -nE '[^[:alnum:]_]add_actor[[:space:]]*\(' -- '*.gd'`） | 调用方 588 处逐处结论：只在本次新入队且入队成功时调 `after_join`，开关关／西游档直接返回，不改变既有入队语义 |
| `XTianqi.on_join`、`wear_left` 末尾 | `on_join` 5 处、`wear_left` 4 处（`git grep -nE '[^[:alnum:]_](on_join\|wear_left)[[:space:]]*\(' -- '*.gd'`） | 调用方 9 处逐处结论：末尾各加一行；`wear_left` 提前 return 改 if 块，原逻辑等价；开关关／西游档空操作 |
| `XTianqiGear.fabao_param` | 14 处（`git grep -nE '[^[:alnum:]_]fabao_param[[:space:]]*\(' -- '*.gd'`） | 调用方 14 处逐处结论：游戏内仅 `actor.gd` `magic_param` 1 处，其余为测试；仅开关开且件带 `jinran` 时乘品阶系数 |
| `XFabaoFeed.reason`／`XSafeSell.reason` | 61 处（`git grep -nE '[^[:alnum:]_]reason[[:space:]]*\(' -- '*.gd'`，含同名别类） | 调用方 61 处逐处结论：预览与实际喂入、安全出售各增一条本命拦截，开关关／西游档恒不拦 |
| `XItemMarks.can_sell`／`sell`／`sellable_gear` | `can_sell` 19 处、`sell` 20 处、`sellable_gear` 12 处（`git grep -nE '[^[:alnum:]_](can_sell\|sell\|sellable_gear)[[:space:]]*\(' -- '*.gd'`） | 调用方 51 处逐处结论：商店、一键出售、挂机卖出各增本命拦截，开关关／西游档恒不拦 |
| `XStarWarehouse.carried_gear`／`deposit_gear` | `carried_gear` 8 处、`deposit_gear` 23 处（`git grep -nE '[^[:alnum:]_](carried_gear\|deposit_gear)[[:space:]]*\(' -- '*.gd'`） | 调用方 31 处逐处结论：星级仓库旧／新页面列表与存入入口均只过滤／拒收启封开开关下的本命，返回原版字串「不可存放」；开关关／西游档零改动 |
| `XEquipment.change` 末尾 | 120 处（`git grep -nE '[^[:alnum:]_]change[[:space:]]*\(' -- '*.gd'`，含同名别类） | 调用方 120 处逐处结论：仅在换装成功后的收尾阶段按四组表内基础件→对应强化件触发 `move_to` 并 `read_touch`；预览不走 `change`，开关关／西游档直接返回 |
| `XTianqiSave.WIRED`／`after_load`／`_migrate`／`_fill` | `after_load` 56 处、`_migrate` 10 处、`_fill` 20 处（`git grep -nE '[^[:alnum:]_](after_load\|_migrate\|_fill)[[:space:]]*\(' -- '*.gd'`） | 调用方 86 处逐处结论：`jinran` 进 `WIRED`，`_migrate` 与 `after_load` 均先按 `XTianqiJinran.on(s)` 守卫，开关关／西游档零写入 |

## 本分支提交

- 42395709f WIP: T598 J2 接线（前一会话中断现场）
- a326fd5b7 合并 github/main
- 446c8b1c6 T598 法宝浸染 J2 接线（含专项 .uid）
- dc5bba705、91d69b50f、96c2b5f45 交付单
- ccd448433 合并 main（含 J1 返修 7822f046c / dev.987）进 luiluu/t598
- 15e79d668 T598 返修：修 P1×1、P2×4、P3×1，专项 54/54、51/51
- 09e8a6f89 T598 交付单（R2 返修与云端选测 46622913952）
- b877396d4 T598 返修 R3：修小o R2 复核 P1-1（星级仓库开关往返持久身份恢复绑定）与 P2-1（普通方桌仓库基础件强化换装／读档搬迁）；专项 58/58、51/51、99/99

可合并
