# 交付：luiluu/xmas-integ

- 车道／工作者：圣诞合批联调（batch/xmas-1216a 跨卡接线）／cc（claude-opus-5-5＋medium）
- 状态：可合并

## 变更记录草稿

## 2026-12-15 【cc·未经审查】圣诞合批联调：红袜补发按种子重生成、商店接 T798 造物、冬青棘环统一口径、九项成就接线、美术 .import 补登（dev.待定）

- 红袜冷读补发（T797×T798）：红袜子改走真实底件后带随机词缀，重新生成会掷出不同词缀。每只红袜改用自己的生成种子派生一条独立装备随机流，并换一个全新的预掷池来生成；生成完换回存档原来的随机流。种子记在实例 `meta.xmas_stocking_seed`、旗标 `stocking_gen_seed` 和账本 `gen_seed` 三处，账本 `gen_seed` 是纯标量。冷读补发用账本里的种子和原实例号重新生成，与原件逐项一致。账本校验按 R5 的规矩：已发的行必须带 0～2147483647 的整数种子，未发的行不许带种子，坏值整行忽略并记 WARNING。按实例号幂等、两种存读次序都只有一件、编号上限照旧。
- 商店造物（T797×T798）：`XXmasShop` 原来找的 `XXmasGear.create_gear` 不存在，现改为直接调 `XXmasGear.create`。合成灵影时，商店在同一事务里掷好三条混沌词缀，经 `forced_affixes` 交给 `XXmasGear.create`，回报的 `chaos_ids` 与灵影身上实际的三条一致。商店词缀的 kind 改成与 T798 相同的 suffix。
- 冬青棘环口径（T797×T798×T801）：大厅的四选一选单改为返回 0～3，商店和见面礼只写 `meta.xmas_holly`，用的是整数，不再写 `xmas_holly_trait`、`xmas_holly_name`、`xmas_holly_state`。旧口径仍兼容：`XXmasShop.holly_index` 认英文键和中文名，`XXmasGear.holly_choice` 读到字符串（包括旧的 `xmas_holly_trait`）会映射成下标。
- 九项成就接线（T804）：原先正式代码里没有任何地方调用 `on_*`／`check_*`，而 `XXmasShop` 去找的 `on_event` 并不存在，所以九项成就一项都不会触发。现由 `XXmasAchievements` 新增四个分派入口，各卡在事件成功后调用：
  - 进树、商店每得一件、红袜入包、灵影合成：`on_shop_event`
  - 树根胜利和树顶第三档天灾／洪荒胜利：`XXmasTrial.settle` 调 `on_trial_settled`
  - 活动坐骑真正入包：`XXmasRewards.commit` 调 `on_mount_obtained`
  - 换装：`XEquipment.change` 调 `on_equip_changed`
  - 吸取成功：`XAffixAbsorb.absorb` 调 `on_absorbed`
- 美术 .import（T805）：补登 27 个 `content/xiyou/img/christmas/*.png.import`。
- 专项：`xiyou_xmas_lobby` 改成整数口径，补 gen_seed 校验 7 例、同种子基线等于原件、进树成就真发奖。`xiyou_xmas_achievements` 新增 integ 段 9 项，覆盖从商店、红袜、合成、试炼结算、换装、吸满等真实入口触发。
- 玩家可见：圣诞九项成就会正常达成并发奖（之前都不会触发）。冬青棘环选定的特效在战斗里会正常生效（之前 T797 写的键 T801 读不到）。

## 交接板

- 下一步：T805 美术还没接进游戏（见下「发现但没修的缺口」），要派一张美术接线卡；T802 合入后在批次上补跑一次圣诞专项。
- 用户试玩说明：圣诞活动成就和称号会达成；冬青棘环的四选一会在战斗里生效。
- 需要用户决定：无（美术摆位本来就在 T805 交付单里等 Kyo 复看）。

## 进度账

- 无（联调修接口，不新增内容）

## 可优化（流程／工具／效率）

- 建议：圣诞各卡之间用「按类名、方法名字符串动态发现」来解耦（`_find_global_script`、`_has_static_method`），名字一改就静默失效，测试也查不出来（本单第 2、4 项都是这样漏的）。合批后同仓的类改成直接调用，编译期就能报错；本单已对 `XXmasShop` 这样改了。`XXmasLobby.TRIAL_CLASS` 和 `XXmasRecords` 的 AUTO_*_CLASSES 还在等 T802，暂时保留。以后拆卡并行时，建议在 A 卡里定死接口签名和存根，而不是靠运行时发现。归派单／规则。

## 第 5 项系统扫结果（圣诞脚本之间互调）

| 检查 | 结果 |
| --- | --- |
| 静态引用 `XXmas*`／`XAffixAbsorb`／`XEquipment` 的 `类.成员`（modes＋tests 全部，脚本对照定义） | 全部有定义，0 个缺口 |
| 字符串动态调用：`has_method`／`call`／`get_script_method_list` | `refresh_xmas_lobby`、`scene_page_open`（map_scene 有）、`enter_root`／`enter_top`／`enter`（XXmasTrial 有）、`xmas_register_records`／`xmas_register_lobby`（各类有）、`stat_equips`（actor 有）都对得上；`run_reserved_inline` 只是测试替身挂点。缺口两处已修：`create_gear`→`create`（第 2 项）、`on_event`→`on_shop_event`（第 4 项） |
| meta 键 | `xmas_holly`：生产方 T797 写的 `xmas_holly_trait` 对不上，已统一（第 3 项）。其余 `xmas_tree_hung`、`xmas_mount`、`xmas_key`、`xmas_sure`、`xmas_extra`、`xmas_uplift`、`xmas_keep_elements`、`xmas_logs` 都是同一张卡内部自产自读，能对上 |
| 信号 | 圣诞脚本没有自定义信号；只有 `draw.connect` 这一类内置信号 |
| 事件监听 | `XXmasTrial.on_trial_end`、`XAffixAbsorb.listeners` 原来都没人订阅；成就改成在 settle／absorb 里直接调用（第 4 项） |
| 合成混沌 | 商店自己掷的三条和 `XXmasGear.create` 另掷的三条不是同一组，回报的 `chaos_ids` 跟实物对不上。已修：`create` 收 `forced_affixes` |
| 自动注册 | `XXmasRecords.AUTO_RECORD_CLASSES` 里的 `XXmasMountBattle`、`XXmasStockingBattle` 是 T802 的，没合入时找不到类会自动跳过，合入后自动生效 |

### 发现但没修的缺口（美术接线，建议另派一张卡）

T805 交来的 27 张图，游戏里一张也没用上，原因都是文件名或路由对不上：

| 位置 | 代码里找的 | T805 实际文件 | 说明 |
| --- | --- | --- | --- |
| `xmas_lobby.gd` TREE_ALIVE／STUMP／SANTA／NOTICE／SNOW_FILE | `lobby_tree_alive.png` 等 | `lobby_eerie_tree.png`、`lobby_eerie_tree_remnant.png`、`$santa_walk.png` | 树图 336×816，与占位的 210 像素高相差很大；圣诞老人是 3×4 行走图，代码按单张整图画。摆位在等 Kyo 复看（T805 交付单），不宜盲接 |
| `xmas_trial.gd` ART | `xmas_tree_root`／`top`／`branch` | `battle_winter_maw_tree.png`、`battle_winter_maw_frozen_branch.png` | 只有两张图，树根用哪张要定；另外 `XDB.image_path` 里没有调 `XXmasTrial.battler_path` 的路由 |
| `xmas_gear.gd` DEFS.art＋`USE_ART_ICONS=false` | `weapon_tree` 等 | `icon_calamity_tree.png` 等 | 图标号段 350000 还要在 `XUI.icon_texture` 加分流（T798 注释写明不在其独占范围） |
| 成就图标 350071～350079、称号图标 350081～350084 | 图标号 | `icon_title_*.png` 4 张 | 同上，要走图标分流；9 个成就图标 T805 没出 |
| `xmas_shop.gd` SHOP_ITEMS.art／`item_art_path` | `item_*.png` | — | 没有调用方，是死接口 |

## 第 6 项依据（.import）

- 加载方式：`XXmasLobby.tex_of` 用 `load(p) if ResourceLoader.exists(p)`，`XXmasTrial.battler_name`／`battler_path` 用 `ResourceLoader.exists`，`XXmasGear.art_path` 给出的也是 `res://` 路径，都没有用 `Image.load_from_file`。
- 导出包只打包导入后的资源，`ResourceLoader.exists` 和 `load` 要靠 `.import` 重映射，缺了 `.import` 导出包里就找不到图。
- 项目里的同类图片一直连 `.import` 一起入库（`git ls-files` 计数）：`content/tianqi` 188/188、`content/sukuna` 62/62、`content/gojo` 21/21。`.gitignore` 只忽略 `**/.import/` 目录，不忽略 `*.import` 文件。
- 新生成的 `.import` 跟 `content/tianqi` 同类 PNG 的导入参数逐行比对过，一致（`diff` 去掉头 20 行的 uid、路径后为空）。

## 验证

- 本机专项（`并行测试.py --full`，并行 2）：xiyou_xmas_core、xiyou_xmas_lobby、xiyou_xmas_gear、xiyou_xmas_trial、xiyou_xmas_rewards、xiyou_xmas_gear_battle、xiyou_xmas_absorb、xiyou_xmas_achievements、xiyou_tianqi_save、xiyou_save_cold_load、xiyou_determinism：11/11 全过（determinism 372、save_cold_load 27、tianqi_save 82、xmas_absorb 66、achievements 81、core 59、gear 76、gear_battle 65、lobby 147、rewards 86、trial 72），用时 123 秒。
- `语法检查.py`：1473 个 .gd，0 个问题。`发行空壳.py check`：117 个脚本、1285 个函数都有。
- 没跑云端：按派单，由总装合批后统一跑全量。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XEquipment.change`（末尾加一行 `XXmasAchievements.on_equip_changed`） | 非测试 8 处（`git grep -nE 'XEquipment\.change\(' -- '*.gd' \| grep -v /tests/`） | 调用方 8 处逐处结论：签名、返回值都没变。新加的一行在非西游档或 XXmas 关时直接返回；西游档只遍历这名角色身上的装备、挑出圣诞件，凑够 6 件才去判成就。8 处行为都不变 |
| `XAffixAbsorb.absorb`（成功后，目标是红袜子时调 `on_absorbed`） | 非测试 2 处（`git grep -nE '\.absorb\(' -- '*.gd' \| grep -v tests`） | 调用方 2 处逐处结论：只在已经成功且目标是红袜子时多调一次；专武吸取不经过，返回值不变 |
| `XXmasTrial.settle`（listeners 前加 `on_trial_settled`） | 1 处（xmas_trial.gd 内部） | 调用方 1 处逐处结论：只读 info，只在胜利且是西游档时记成就，不改 info，也不影响 listeners |
| `XXmasRewards.commit`（坐骑真入包后加 `on_mount_obtained`） | 1 处（battle_logic.gd:4823） | 调用方 1 处逐处结论：只在坐骑真正入包那一刻调用，保底和获得记录的顺序不变 |
| `XXmasShop.buy`／`claim_welcome_gift` 的冬青棘环参数由 String 改为任意类型（整数为主，兼容字符串） | 非测试 3 处（xmas_lobby.gd:338、344、436） | 调用方 3 处逐处结论：三处都已改成传整数，非冬青棘环条目会忽略这个参数。返回值 `holly_choice` 由字符串改为整数，没有调用方读它（测试除外） |
| `XXmasShop._create_and_add_stocking` 加 `gen_seed` 参数 | 2 处（grant_stocking、XXmasClock._restore_stocking_to_save） | 调用方 2 处逐处结论：正常发放不传、自己掷；补发传账本种子。参数默认 -1，旧调用照常可用 |
| `XXmasClock._persist_state` 第 6 个参数由没用到的 `_item_snapshot` 改为 `gen_seed` | 5 处，都在 xmas_clock.gd 内 | 调用方 5 处逐处结论：已发的 4 处都传了种子，取自红袜实例 meta 或旗标；未发那 1 处不用传 |
| `XXmasGear.create` 认 `opts.forced_affixes`（只对灵影） | 4 处（xmas_shop、xmas_rewards 经 grant、tests） | 调用方 4 处逐处结论：只有商店合成会传这个参数；其余不传，照旧自己掷 spirit_chaos |
| `XXmasGear.holly_choice` 兼容字符串 | 1 处（xmas_gear_battle.gd:270） | 调用方 1 处逐处结论：整数 0～3 照旧；字符串映射成下标；坏值仍按 -1 处理 |

## 本分支提交

- ab02943b3 第 1 项：红袜冷读补发按生成种子重生成
- 7e3574ea9 第 2～4 项：create、冬青棘环整数口径、九项成就接线
- 1bc60a0da 第 6 项：27 个 .png.import
- （本交付单提交）

## R1 返修（T806 复核退回：P2 一条、P3 三条；另查协调转来的 lobby 偶发）

- 执行：cc（claude-opus-5-5＋medium，原执行方窄修）。依据私密仓 `协作交接/核查报告/T806_复核.md`（49d0b432）。没动 `xmas_shop.gd`、`xmas_gear.gd`（T807、改字两条分支都从 ac07dd6cd 切出，避免冲突）；天启篇零改动。
- **P2 冷读补发漏登「守岁」**：`XXmasClock` 新增 `_ensure_vigil`，直接调 `XXmasAchievements.on_stocking_obtained`，也就是和正常入包同一个 `grant`。本档已达就跳过，`ach_paid` 已记就不再发奖，非西游档（启封）直接返回。挂在四处：`_restore_stocking_to_save` 的两个成功出口（补回原件、按种子重生成）、`after_load` 的「档里已有袜」分支（覆盖已带袜但缺本档成就的旧档）、`try_deliver` 的已有袜分支。补登不走 `notify_achievement`，商店事件监听不会多收一次 vigil。
  - 新断言（lobby）：`sock_persist.cold_restore_registers_vigil`（冷读补发后本档已达、`ach_paid` 有、事件计数仍 1）；`old_save_missing_vigil_prepared`／`old_save_with_sock_backfills_vigil`（抹掉本档成就和 `ach_paid` 后存档，再冷读：补登，`ach_paid` 只有一条，金钱不变）；`vigil_backfill_saved_then_reload_idempotent`（再存再读不重复）；三次重进不重复（`saved_after_recover_still_one` 加了本档成就）；启封档 `r3_probe.tianqi_bypasses_ledger` 加「无守岁」。
- **P3-1 大厅坏快照误拒合法词缀**：`r4_regen.*` 不再硬写「yep 不许有 elementAmplify、伤害取值为 0、yep 必须是字典、augmentSlots 必须是数组」。改成以同种子正常存读档基线（slot 6）为准，逐项比 atypeId、yep、equipment、augmentSlots 和整件，伤害取值也与基线相比。失败时打印每个子句和逐字段差异。另外新增 `r4_regen.amp_seed_with`／`amp_seed_without`：在种子 0～511 里各取第一个带、不带 elementAmplify 的种子，验证同种子两次重生成逐项相等、存读档后 yep 和伤害取值不变、能试穿。
- **P3-2 开发期无种子账本行**：照核查结论按严格校验验收，没改（发布窗口未开，正式玩家不会有这种行）。
- **P3-3 文件末尾空行**：`xmas_achievements.gd`、`tests/xiyou_xmas_achievements.gd` 已去掉，`git diff --check` 干净。
- **lobby 偶发（协调 msg_4f1e556b798c）**：
  - 根因一：测试里新开局（`XState.new_game`）的随机主种子每次都是随机的，见面礼抽取、红袜首发种子、灵影模板随机行都由它派生。`craft.ok.three_distinct_chaos` 按「灵影词缀里落在混沌池的条数＝3」去数，但模板自身的随机行也可能合法地掷到池里的词缀，所以偶尔不等于 3。现改为以合成回报的 `chaos_ids` 为准：三条不同、都在混沌池里、都写进了实物词缀记录。
  - 根因二：`r4_regen.*` 的硬结构子句会随红袜种子变（同 P3-1），已改。
  - 测试侧加 `_fix_random`：`_new_xiyou_save`、`_new_tianqi_save`、`_r3_new_slot_save` 按建档次序派生固定主种子，整份专项每次走同一路径。档身份用 `orb_seed`，不受影响。
  - 复跑（lobby 与 xmas_core 并行 2）：改完断言前的 4 轮里有 1 轮卡到 600 秒超时（rc=142，用户态 CPU 83 秒；其余正常轮约 18 秒）。stderr 停在 1C 坏实例号段之后，stdout 有缓冲，没能定位到具体哪一步。种子固定后又出过一次 r4_regen 4 条失败，逐字段差异为空，说明挂在旧的硬结构子句上。拆子句改基线比较后，**连跑 6 轮全过**（153/153），最后整组又过一轮，没再复现超时。卡住的根因**没坐实**：如果总装合批全量再见到 lobby 超时，请把日志转给我。
- 本机验证（Godot 4.7.2，`并行测试.py --full --jobs 2`）：xmas_lobby 153/153、xmas_core 59、xmas_gear 76、xmas_trial 72、xmas_rewards 86、xmas_gear_battle 65、xmas_absorb 66、xmas_achievements 81、tianqi_save 82、save_cold_load 27，10/10 全过。`语法检查.py` 1473 个、0 问题。`发行空壳.py check` 117 个脚本、1285 个函数都有。没跑云端。
- 动了的共用函数：没有改签名。`XXmasClock.after_load`／`try_deliver`／`_restore_stocking_to_save` 只在已有袜或补发成功之后多登一次成就，返回值不变。
