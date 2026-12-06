# 交付：luiluu/t728

- 车道／工作者：T728 种族伤害原生盾走来源钩子＋T680 消融汇总剔除中止场（cc，Opus＋medium）
- 状态：可合并

## 变更记录草稿

## 2026-12-06 【cc·未经审查】天启篇坚不可摧：种族伤害扣原生盾也按来源判击破；T680 消融汇总剔除中止场、按回合中位数出表（dev.待定）

- 对应 T680 复核 R1 的 P3-2、P3-3。
- P3-2：`modes/xiyou/core/shield_ledger.gd` `absorb_race`（种族伤害先扣账本、再扣原生护盾）扣原生护盾时，补调 `XTianqiRunewordSigs.on_native_shield_absorbed`，与常规吸收 `XBattler.absorb_shield` 同一个来源钩子。原来这条分支直接扣 `b.shield`、绕开钩子：持有者自己给的 100 盾被种族伤害扣完、另一来源 200 盾还在时，坚不可摧倍率仍是 1.0（常规吸收同条件已是 0.8）；现在同样取 0.8。钩子受 `XTianqiRunewordSigs.on()`（即 `XTianqi.active`＋`ENABLED`）守卫，西游档不进这条分支。不改伤害数值。
- P3-3：`tests/virtual_player/t680_runeword_ablation.gd` 自动汇总按三态判（同 T527 胜率三态）给每场标 `state`（胜／负／超时／中止），汇总（`summary`、`T438_ROW`、新增 `ablation_<模式>_summary.md`）只算剔除中止后的有效场，出回合中位数与胜场回合中位数、中止剔除数和超时数；逐场 `cases` 仍保留全部并带 `state`。
- 专项 `xiyou_tianqi_runeword_sigs` 补 `t728_race_damage_native_shield_hold_by_source`：种族伤害 120 打穿持有者盾 100、另一来源盾 200 尚在（剩 180）时取 0.8；对照种族伤害 60 只扣持有者盾一部分时仍是 1.0。

## 交接板

- 下一步：无新增
- 用户试玩说明：无可见变化（天启篇坚不可摧在种族伤害打破护盾时也会触发减伤）
- 需要用户决定：无

## 进度账

- 无

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XShieldLedger.absorb_race` | 1 处非测试调用（`git grep -nE '[^[:alnum:]_]absorb_race[[:space:]]*\(' -- '*.gd'`：`modes/xiyou/core/race_battle.gd:452`） | 调用方 1 处逐处结论：签名与返回 `{remaining, absorbed}` 不变，扣盾量不变；只在天启篇且招牌开启时多调一次来源钩子记账，`race_battle.gd` 拿到的结果与改前完全一致；西游档 `on()` 为假，行为零变化 |

## 测试

- 本机（临时 HOME、`--audio-driver Dummy`、整机 Godot ≤4）：`xiyou_tianqi_runeword_sigs` 43/43（含新项）、`xiyou_shield_ledger` 232/232、`xiyou_tianqi_runewords` 35/35。
- 消融汇总冒烟（A／D 档 32 层 2 种子、短回合上限）：`00_项目管理/交付截图/luiluu_t728/消融汇总冒烟_all_on_summary.md`、`消融汇总冒烟_run.log`；这轮没有中止场（aborted=0），剔除分支只靠代码走读，没造出中止场实测。
- 云端选测：<https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47622799497> 通过（提交 fb2292153，6 个作业全过）。

## 本分支提交

- fb2292153 T728：种族伤害扣原生盾走来源钩子＋专项；T680 消融汇总三态判剔除中止场、按回合中位数出表
