# 交付：luiluu/t809

- 车道／工作者：T809 圣诞装备开放星级仓库、红袜子防复制与见面礼禁存／小A（Gemini 4 Neon High，中高档）
- 基准提交：`c708075a2`（`batch/xmas-1216a`）
- 状态：可合并

## 变更记录草稿

## 2026-12-16 【小A·未经审查】T809 圣诞装备开放星级仓库跨档存取、红袜子离档防复制账本与见面礼禁存（dev.待定）

- 圣诞装备放开星级仓库（`modes/xiyou/core/xmas_gear.gd`、`modes/xiyou/core/xmas_shop.gd`、`modes/xiyou/core/fabao_feed.gd`、`modes/xiyou/core/star_warehouse.gd`）：
  - 去掉圣诞装备新建定义与实例上的 `PushDct` 标记，并在 `XStarWarehouse.push_dct` 中对圣诞活动件放行，确保 T809 之前旧档里已带 `PushDct` 的圣诞装备也能存入星级仓库；「不可出售」（`XXmasGear.is_bound`）与「不可喂养法宝」（`XFabaoFeed.reason` 显式补接 `XXmasGear.is_bound(item)`）保持不变，解锁后仍不可卖、不可喂法宝。
  - 普通圣诞装备说明卡绑定行改为「`圣诞限定：不可出售、不可喂养法宝`」。
  - `XStarWarehouse.withdrawable_gear`、`withdraw_gear` 与 `deposit_block_reason` 接入 `_xmas_blocked`（复用 `XXmasGear.blocks_gain`），启封档与空档看不到、取不走、存不进西游圣诞装备，天启篇零改动。
  - 全部 18 件圣诞装备（12 件商店装备含冬青棘环 `meta.xmas_holly`、4 只坐骑、灵影 3 条随机混沌神话、红袜子已吸特效 `_codexAbsorbed29` 与 `meta.xmas_stocking_seed`）存入星级仓库后换另一个西游档冷读取出，逐字段与原件一致（仅按规则重分配目标档 `instanceId`、经 `XSaveSlim` 剔除无用选项表 `equipment.affixes`）。
- 圣诞老人见面礼装备禁存星级仓库（Kyo 12-16 追加，`modes/xiyou/core/xmas_gear.gd`、`modes/xiyou/core/xmas_shop.gd`、`modes/xiyou/core/star_warehouse.gd`）：
  - 见面礼发放时在实例 `meta` 写入专用标记 `xmas_welcome_gift = true`（`XXmasGear.META_WELCOME_GIFT`），并将说明卡绑定行改为「`圣诞见面礼：不可出售、不可存入星级仓库、不可喂养法宝`」；该标记随存档落盘，解锁、改词条、镶嵌宝珠与存档冷读后均不丢失。
  - 在 `XStarWarehouse` 抽出共用存入判定 `deposit_block_reason(s, rec)`、`can_deposit_gear(s, rec)` 与 `depositable_gear(s)`，`deposit_gear`、单件界面与后续 T810 批量存取统一走同一判定；见面礼装备被拒时返回提示「`见面礼装备不可存入星级仓库`」。同款通过圣诞商店购买的装备不带该标记，照常可存。
- 红袜子离档防复制账本（`modes/xiyou/core/xmas_clock.gd`、`modes/xiyou/core/star_warehouse.gd`、`modes/xiyou/core/warehouse.gd`）：
  - 红袜子轻量账本（`xmas_stocking_v1.json`）已发行新增必选布尔标量 `departed`（并与存档旗标 `stocking_departed` 同步），采用永久单调锁（`false → true`，永不回退）。
  - 红袜子存入星级仓库前由 `XXmasClock.before_star_deposit` 先把账本落盘为 `departed = true`（若账本损坏或写盘失败则拒存并返回「`红袜子账本异常，暂时不可存放`」，堵死「仓里有袜、账本未记离档」的复制窗口；若后续星级仓库文件写盘失败，由 `rollback_star_deposit` 回滚账本与内存旗标）。
  - 其余离档路径同步覆盖：方桌大厅本档仓库 `XWarehouse.deposit` 未离档，不标 `departed`；重置本档方桌仓库 `XWarehouse.remove` 清空红袜时立即调 `on_stocking_lost` 标 `departed = true`；其他方式（如 `lose_gear`）移除后，`XXmasClock.sync_persistence`／`after_save` 检测到本会话已发且背包／穿戴／方桌仓库均无红袜时自动落记 `departed = true`。
  - `_needs_recovery`、`stocking_delivered`、`stocking_pending`、`sample` 与 `try_deliver` 统一拦截已离档／已发记录、旧版缺 `departed` 账本行及损坏账本，一律安全降级为不补发且不在窗口期重发；旧版缺 `departed` 账本若原档仍持有红袜，在存仓时平滑升级落记 `departed = true`。
  - 换档取出外档红袜子后，`after_save`／`after_load` 不替未触发过红袜流程的目标档误建补发账本，杜绝目标档借备份槽反向复制。
- 未改动任何星级仓库界面文件（`modes/xiyou/ui/star_warehouse.gd` 零改动），未触碰 T808 范围（GM 测试模式、`affix_absorb.gd`、`xmas_stocking_battle.gd`）。
- 玩家可见：圣诞商店装备、掉落坐骑、合成坐骑「圣冬雪夜灵影」与「圣诞老人的红袜子」可存入星级仓库跨西游档取用；见面礼送出的 50 级装备仅限本档使用，不可存入星级仓库；对应装备说明卡与存仓拒绝提示已同步更新。

## 玩家可见改动文字清单

| 位置 | 改动前 | 改动后 |
| --- | --- | --- |
| `modes/xiyou/core/xmas_gear.gd`（普通圣诞装备说明卡绑定行） | `圣诞限定：不可出售、不可存入星级仓库、不可喂给法宝` | `圣诞限定：不可出售、不可喂养法宝` |
| `modes/xiyou/core/xmas_gear.gd`（圣诞老人见面礼装备说明卡绑定行） | `圣诞限定：不可出售、不可存入星级仓库、不可喂给法宝` | `圣诞见面礼：不可出售、不可存入星级仓库、不可喂养法宝` |
| `modes/xiyou/core/star_warehouse.gd`（存入见面礼装备时的拒绝提示） | `不可存放` | `见面礼装备不可存入星级仓库` |
| `modes/xiyou/core/star_warehouse.gd`（红袜子账本损坏或写盘失败拒存提示） | 无（新增安全兜底） | `红袜子账本异常，暂时不可存放` |

## 其它「每档一次」发放／合成跨档漏洞排查结果

| 系统／条目 | 记账与幂等口径 | 跨档存星级仓库是否可钻空子 | 处理结论 |
| --- | --- | --- | --- |
| 圣诞老人的红袜子（8216，`XXmasClock`） | 独立按档账本 `xmas_stocking_v1.json`，原逻辑在「本档无红袜」时按 `gen_seed` 冷读补发 | **有漏洞**（存进星级仓库后冷读旧档／窗内重进会多补一只；外档取出后若误建账本可借备份档复制） | **已修复**：新增单调 `departed` 标量＋存仓前先写账本＋其他离档途径同步标记＋旧账本／坏账本安全降级不补发＋目标档不误建补发账本 |
| 圣诞老人见面礼（50 级随机装备，`XXmasShop.claim_welcome_gift`） | 按档 `flags.xmas_2026.welcome_claimed` 每档一次 | **有漏洞**（可反复开新西游档白领 50 级圣诞装备存进星级仓库） | **已修复**（按 Kyo 12-16 追加指令）：实例打 `meta.xmas_welcome_gift = true` 专用标记，在 `XStarWarehouse.deposit_block_reason` 统一拦截禁存 |
| 圣诞商店 12 件装备限购（`XXmasShop.buy`） | 限购计数与已得史记在 `flags.xmas_2026.shop` 与 `history.shop`，不查背包存量，无冷读补发账本 | 无补发／重买漏洞（存进仓库后本档商店 `left()` 仍为 0） | 无需额外防复制；正常开放存星级仓库 |
| 四只树顶掉落坐骑（8211～8214，`XXmasRewards`） | 独立保底计数与获得史记在 `flags.xmas_2026.rewards.pity` 与 `history.mounts`，无冷读补发账本 | 无补发／刷保底漏洞（存进仓库不重置保底、不重复触发掉落或「驯鹿成群」） | 无需额外防复制；正常开放存星级仓库 |
| 圣冬雪夜灵影合成（8215，`XXmasShop.craft_spirit_mount`） | 按引用 `is_same` 原子消耗两父坐骑，无每档上限与冷读补发账本；与星级仓库 `o_withdraw_txn` 取出事务兼容（存档提交取走，不存档退回父件且产物不落盘） | 无复制漏洞；合成产物 3 条混沌神话跨档完整保留 | 无需额外防复制；正常开放存星级仓库 |
| 九项成就与四个称号（`XXmasAchievements`） | 本档 `XAchievement.party_has`＋`history.ach_paid` 去重；取出仓库不触发商店／坐骑／守岁成就 | 无跨档重复领奖漏洞（`XXmasClock.after_load` 对从仓库转入且本档未触发红袜流程的红袜不再补登「守岁」） | 已收口于 `XXmasClock.after_load` |

## 交接板

- 下一步：可并入 `batch/xmas-1216a`；T810 星级仓库批量存取可直接调用 `XStarWarehouse.deposit_block_reason(s, rec)`／`can_deposit_gear(s, rec)`／`depositable_gear(s)`，与单件存入保持完全一致的判定。
- 用户试玩说明：除见面礼送出的那件 50 级装备外，其余全部圣诞活动装备、四只坐骑、灵影与红袜子均可存入星级仓库给其他西游档取用；红袜子离档后不会在原档重读时多出一只。
- 需要用户决定：无。

## 进度账

- T809 圣诞装备开放星级仓库＋红袜子防复制＋见面礼禁存：0% → 100%。

## 可优化（流程／工具／效率）

- 顺手修复 `tests/xiyou_xmas_gear.gd` 中 `_test_load_conflict` 既有的偶发断言：原代码用 `JSON.stringify(second.affixIds)`（存前 `int`）直接与冷读回来的 `JSON.stringify(in_bag[0].affixIds)`（读后 `float`）比对，当随机词缀非空时必然因 `123` vs `123.0` 误报失败；现统一经 `_wh_norm` 规范数值后比对，消除随机偶发。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XStarWarehouse.push_dct` | 非测试 2 处（`git grep -nE '(^\|[^[:alnum:]_])push_dct\(' -- '*.gd' \| grep -v '/tests/'`：`star_warehouse.gd:157`、`fabao_feed.gd:61`） | 调用方 2 处逐处结论：仅对圣诞活动件放行（兼容旧档残存 `PushDct`）；冠军戒指及原版 `<PushDct>` 物品照旧拦截；`fabao_feed.gd` 已同步补接 `XXmasGear.is_bound(item)` 保持禁喂法宝 |
| `XStarWarehouse.deposit_gear`（抽出共用 `deposit_block_reason`／`can_deposit_gear`／`depositable_gear`，并接入红袜 `before_star_deposit`／`rollback_star_deposit`） | 非测试 1 处（`git grep -nE 'XStarWarehouse\.deposit_gear\(' -- '*.gd' \| grep -v '/tests/'`：`ui/star_warehouse.gd:227`） | 调用方 1 处逐处结论：签名与返回值约定（空串成功、非空串即提示文字）不变；UI 原样弹出「见面礼装备不可存入星级仓库」或账本异常提示；非圣诞装备行为零变化 |
| `XStarWarehouse.withdrawable_gear`／`withdraw_gear`（增加 `_xmas_blocked` 守西游档） | 非测试各 1 处（`git grep -nE 'XStarWarehouse\.(withdrawable_gear\|withdraw_gear)\(' -- '*.gd' \| grep -v '/tests/'`：`ui/star_warehouse.gd:83`、`231`） | 调用方 2 处逐处结论：签名不变；西游档可正常列取圣诞装备，启封档与空档过滤不列且不可取出，原物留仓，非圣诞装备零变化 |
| `XFabaoFeed.reason`（增加 `or XXmasGear.is_bound(item)`） | 非测试 2 处（`git grep -nE '(^\|[^[:alnum:]_])reason\(' -- '*fabao_feed.gd'`：`feed` 与 `eligible`） | 调用方 2 处逐处结论：签名与返回提示「限定装备无法喂入」不变，去掉圣诞件 `PushDct` 后仍保证全部圣诞装备解锁也不可喂法宝 |
| `XWarehouse.deposit`／`remove`（本档方桌仓库存入红袜不触发离档；重置仓库清空红袜通知 `XXmasClock.on_stocking_lost`） | 非测试各 1 处（`git grep -nE '(^\|[^[:alnum:]_])(remove\|deposit)\(' -- '*warehouse.gd'`：`ui/warehouse.gd:278`、`warehouse.gd:77`） | 调用方 2 处逐处结论：仅对红袜生效，其余物品与魔冠／云裳逻辑零变化 |
| `XXmasClock.after_load`／`after_save`／`sync_persistence`／`sample`／`try_deliver` | 非测试调用：`after_load` 1 处（`xsave.gd:379`）、`after_save` 2 处（`xsave.gd:49`、`153`）、其余在 `xmas_clock.gd` 内部 | 逐处结论：仅西游档生效，天启篇与空档零读写；未离档合法红袜冷读补发与既有 R2～R5 探针全部保持不变；离档／旧账本／坏账本一律不补发 |
| `XXmasGear.build`／`note_of`／`finalize` 与 `XXmasShop._finalize_xmas_instance`／`_fallback_template` | 模块内部调用 | 逐处结论：去掉新件 `PushDct`、更新绑定提示行、为见面礼写入 `meta.xmas_welcome_gift = true` 与见面礼说明卡文案 |

## 验证

- 语法检查（`python3 03_再刷重制_Godot/07_开发环境/语法检查.py`）：1477 个 `.gd`，0 个问题。
- 发行空壳（`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`）：117 个脚本，1285 个函数都有，退出 0。
- 本地 `--affected`（`CHECK_JOBS=2 03_再刷重制_Godot/07_开发环境/检查.sh --affected c708075a2`，并行 2，未跑云端）：
  - 文档与登记检查、回退开关检查、探针登记、天启篇存档字段登记、随机守卫（120 个天启篇脚本 0 违规）、MV 文件守卫（16/16）、界面参照服务守卫（12/12）、导出包排除检查、发行空壳检查、切场景后调用扫描（0 处）：全部通过。
  - 45 个受影响 Godot 场景全部一次通过（含 `xiyou_star_warehouse` 99/99、`xiyou_warehouse` 32/32、`xiyou_warehouse_crown` 153/153、`xiyou_fabao_rework` 113/113、`xiyou_fabao_99_scale` 113/113、`xiyou_fest_reward` 56/56、`xiyou_save_seal` 127/127、`xiyou_save_slim` 126/126、`xiyou_t745_crown` 183/183、`xiyou_t771_weapon_rework` 137/137、`xiyou_t784_quality_top` 50/50、`xiyou_ui_skin_card_n` 99/99、`xiyou_yunshang_shop` 458/458、`xiyou_rimuru_rework` 945/945、`xiyou_xufeng_rework` 66/66、`tianqi_jinran_bind` 77/77、`xiyou_event_compare`／`b`／`c`／`d` 等，零偶发）。
- 全部圣诞专项（注：仓库内 `tests/xiyou_xmas_*.tscn` 共 10 项，无第 11 项，全部跑过，均 0 失败）：
  - `xiyou_xmas_absorb.tscn`：66/66
  - `xiyou_xmas_achievements.tscn`：81/81
  - `xiyou_xmas_art.tscn`：26/26
  - `xiyou_xmas_core.tscn`：59/59
  - `xiyou_xmas_gear.tscn`：88/88（新增 T809 全 18 件跨档逐字段一致、启封档不可见不可取、旧档 `PushDct` 兼容、见面礼禁存／解锁改词条镶嵌后仍禁存／同款商店件可存／冷读后仍禁存等专项断言）
  - `xiyou_xmas_gear_battle.tscn`：65/65
  - `xiyou_xmas_lobby.tscn`：172/172（新增 T809 红袜存入星级仓库→窗外与窗内重进不补发、换档取出→原档重进不补发且目标档不误建账本、取回再存回永久单调、lose_gear／重置方桌仓库离档不补发、旧版缺 `departed` 账本安全降级与存仓升级、账本写失败拒存、仓库写失败回滚等专项断言）
  - `xiyou_xmas_mount_battle.tscn`：90/90
  - `xiyou_xmas_rewards.tscn`：86/86
  - `xiyou_xmas_trial.tscn`：72/72
- 其余必跑专项（最终代码下 `并行测试.py --jobs 2 --full`）：
  - `xiyou_save_cold_load.tscn`：27/27
  - `xiyou_determinism.tscn`：372/372
- 没跑云端：按 T809 派单要求本机验收、不跑云端。

## 本分支提交

- （本单代码、测试与交付单提交）
