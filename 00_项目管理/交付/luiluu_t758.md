# 交付：luiluu/t758

- 车道／工作者：天启篇战斗核心·坚不可摧来源补漏（甲档）／cc（Opus＋medium）
- 状态：可合并

## 变更记录草稿

## 2026-12-08 【cc·天启篇·未经审查】舍身转盾与蚀术误伤扣盾补坚不可摧来源（dev.待定）

- T749 主核（`协作交接/核查报告/T749_主核报告.md` 第二、三节）发现两处护盾增减绕过了 2M 坚不可摧的来源钩子，本卡补上。
- `XAlienBattle.route_shield`（舍身／奉献把护盾转给绑定队友）：原来直接写 `t.shield`，来源队列里没有这段，队友挨打时 `absorb_shield` 在队头补一段「非坚不可摧」记录，持有者给的盾转过去被打穿也不触发承伤 −20%。现在照 `XBattler.add_shield` 的写法，增量走 `on_native_shield_added`，负增量走 `on_native_shield_revoked`。施放者仍取 `set_shield_caster` 显式值或当前行动者，也就是原施放者，舍身者只是中转。
- `XAlienBattle.erosion_shield`（蚀术把伤害改成只扣护盾）：目标是我方角色（混乱等情况误伤队友）时，按实际扣掉的量走 `on_native_shield_absorbed`，和普通受击结算相同；敌人不在来源队列里，钩子直接返回。扣盾数值不变。
- 隔离：两处钩子都要求 `t is XActor and XTianqiRunewordSigs.on()`，后者最终看 `XTianqi.active`，钩子内部还会再判 `BATCH_2M` 和本场 `_active`。西游档短路，零改动。
- 不改的地方：`alien_battle.gd` `pay_hp` 里空壳用护盾付费属于自耗，按设计不触发击破，保持现状。`tianqi_horsemen.gd` `_lose_hp(through_shield)` 的 `t.shield = 0` 只用在 `hp + shield` 的必杀伤害上，目标必死，漏判没有实际后果；本卡不改，理由同 T749 主核表。
- 玩家可见：天启篇里，坚不可摧持有者给的护盾经「舍身」转给队友后被打穿，队友当回合承伤也会 −20%。

## 交接板

- 下一步：换家核查（小o）。T749 还没合进 github/main，所以状态先写「进行中」。T749 合入 main 后把本分支 rebase 到 github/main 再标可合并（本卡从 T749 头 7fb9762ef 切出）。
- 待交叉核查：`cd63221b8`（luiluu/t758），请小o 甲档换家核查：route_shield 的施放者取值（原施放者，不是舍身者也不是 source_of）、负增量 revoke 分支、erosion_shield 的 absorb 取值（`min(max(0, shield), value)`），以及新断言的手算期望。

## 验证

| 项目 | 结果 |
| --- | --- |
| `xiyou_tianqi_runeword_sigs`（无头，临时 HOME，Dummy 音频，占槽，perl alarm 300） | 48/48，退出码 0。新增 `t758_sacrifice_shield_hold_by_source`、`t758_erosion_friendly_shield_hold_by_source` |
| 反证：只回退 `alien_battle.gd` 再跑同一场景 | 46/48，两条新断言都失败：舍身转来的持有者盾被打穿后承伤 1.0；蚀术打穿后承伤 1.0、FIFO 合计 300 对不上剩盾 180 |
| `xiyou_alien_affix`（西游档异化词条，含 sacrifice／erosion） | 2184/2184，退出码 0 |
| 语法检查 | 1371 个 .gd，0 问题 |
| `发行空壳.py check`、`回退开关覆盖.py` | 都是退出码 0；回退开关就是现有的 `XTianqiRunewordSigs.BATCH_2M`，没有新增开关 |
| 云端选测 | 255 个场景、8 片，254 过。唯一失败的是 `xiyou_honghuang_monument` `rollback.stage3_decay_restored [0, 5]`（66/67）：大厅三阶衰减回退，与护盾无关，在 main 6d772af87（T736 合入点）上就已经失败。`xiyou_determinism` 372/372。测试提交 `cd63221b8`，基准 `f08b3834c`，[云端选测](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48113737764) |
| `xiyou_virtual_player`（本机无头） | 16/16，退出码 0 |

- 新断言的期望值：舍身场景里，持有者给舍身者 100，转给队友后变成 100；普通施放者再直接给队友 200，FIFO 合计 300，和盾值一致。打 120：剩 180，承伤 0.8。对照组是普通施放者给舍身者 100、转过去后打穿，承伤 1.0。蚀术场景里，持有者给 100、蚀术者给 200，蚀术 120：剩 180，FIFO 也是 180，承伤 0.8，生命不变。对照组只有持有者给的 100，蚀术 60：剩 40，承伤 1.0。
- 舍身用例的扣盾直接调 `absorb_shield`。它是 `executeHpDamage`、`gainHp`、`setHp` 共用的扣盾钩子。不在行动内调 `execute_hp_damage` 时，`_action_resources` 是空的，会在 `battle_logic.gd:3757` 报错，所以没走这条路。蚀术用例的夹具把武器直接放进武器栏，和 T749 西游档夹具一样，因为 `XEquipment.change` 会拒绝本人武器类型不合的本体；选定技能从本人原有主动技里取第一个在 attack 名单上的（`ready()` 有这个要求）。
- virtual_player：没有单独跑基准对比。改动只在两种情况下起作用：一是舍身转盾，二是蚀术打到我方角色，而且都要在天启篇里。钩子只改 2M 的来源队列，承伤只有在坚不可摧持有者的盾被打穿时才会变。虚拟玩家要是没同时用到 73 号坚不可摧和舍身，结果就不会变。本机 `xiyou_virtual_player` 16/16，云端 `xiyou_determinism` 372/372。

## 调用方逐处结论

- `route_shield` 1 处：`battler.gd:337` `add_shield`。签名和返回值都没变，只是在转盾成功后多调一次来源钩子。原来那条路（盾留在自己身上）的钩子照旧在 `add_shield` 末尾调用，转走时那里已经提前返回，所以不会重复记账。
- `erosion_shield` 3 处：其中 `battle_logic.gd:3747` 是正式调用，签名、返回值和扣盾数值都没变；另外两处是本卡新加的测试断言。
- `sync_relations` 7 处、`_shield_loss` 1 处：是 T749（7fb9762ef）的改动，本卡从 T749 头切出所以被一起统计到，T758 没有改这两个函数。

## 可优化（流程／工具／效率）

- 无
