# 交付：luiluu/t749

- 车道／工作者：T749 连命词缀扣盾走统一护盾来源钩子（小A，Neon＋high，P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-08 【小A·未经审查】天启篇坚不可摧：连命词缀扣盾改走统一 absorb_shield 来源钩子（dev.待定）

- 对应 T725 小o 核查 P2-1（私密仓 `协作交接/核查报告/T725_核查报告.md`）。
- 根因：`modes/xiyou/core/alien_battle.gd` `_shield_loss`（原 1401 行）对连命（天启篇瘟疫线「共生」`lifelink`）角色的直接 `gain(hp)`／`gain_hp_outside`／`set_resource` 扣血路径直接写 `b.shield -= take`，绕过了统一原生护盾吸收钩子 `XBattler.absorb_shield`（`battler.gd:352`），导致坚不可摧（2M `shield_hold`）既未触发本回合承伤 -20%、原生护盾 FIFO 分段账也漏扣 120。
- 修复：`XAlienBattle._shield_loss` 改为复用 `b.absorb_shield(-value)`（剩余 `rest <= 0.0` 时显式返回 `0.0` 避开 `-0.0`）。在天启篇下，连命直接扣盾与常规受击／种族伤害走同一套来源钩子（`XTianqiRunewordSigs.on_native_shield_absorbed`），坚不可摧按来源判击破且 FIFO 队列同步扣减；在西游档下，`XTianqiRunewordSigs.on()`（经 `XTianqiRunewords.on()` → `XTianqi.active`）恒为 `false` 直接短路，且插件 `ShieldSystem.damageReduction` 为 `0.5`，西游档零改动。
- 回归断言：在 `tests/xiyou_tianqi_runeword_sigs.gd` 新增 3 组断言：
  - `t749_lifelink_shield_hold_by_source`：天启篇真实共生装备建池，覆写 T725 P2-1 实证（坚不可摧 100＋普通 200，`gain_hp_outside(-120)` → 剩盾 180、FIFO 合计 180、承伤 0.8、池不变）、未破对照（`-60` → 剩盾 240、FIFO 240、承伤 1.0）、穿盾减半（100 盾吃 `-200` → 剩盾 0、FIFO 清空、承伤 0.8、池扣 50）；
  - `t749_lifelink_without_shield_hold_unchanged`：无坚不可摧时连命扣盾数值不变（100 盾吃 `-60` 剩 40 池不变；100 盾吃 `-120` 剩 0 池扣 10；承伤恒 1.0）；
  - `t749_lifelink_xiyou_isolated`：西游档（`XTianqi.active == false`）连命走 `gain_hp_outside(-120)` 不触发天启篇钩子，剩盾 0、池扣 10。

## 交接板

- 下一步：无新增（待小o 换家核查后合入）
- 用户试玩说明：无界面变化（天启篇瘟疫线「共生」词缀在直接扣血破盾时，坚不可摧减伤现在会一致触发）
- 需要用户决定：无

## 进度账

- 无

## 可优化（流程／工具／效率）

- 建议：`alien_battle.gd:1157`（舍身／天启篇饥荒线「奉献」`sacrifice` 转盾）直接写 `t.shield = maxf(0.0, t.shield + v)`，未经过 `t.add_shield` 的 `on_native_shield_added` 钩子；若天启篇有「坚不可摧持有者给奉献者加原生盾并转给队友」组合，可另开小单排查补齐来源记账。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XAlienBattle._shield_loss` | 1 处（`git grep -nE '[^[:alnum:]_]_shield_loss[[:space:]]*\(' -- '*.gd'`：`modes/xiyou/core/alien_battle.gd:1422`） | 调用方 1 处逐处结论：仅在 `XAlienBattle.route_life_gain`（其唯一调用方为 `modes/xiyou/core/resource_context.gd:171`，参数 `b: XBattler`）的连命分支调用；签名与返回值语义不变，天启篇多走统一 `absorb_shield` 来源钩子使坚不可摧与 FIFO 一致生效，西游档由 `XTianqiRunewordSigs.on()`（`XTianqi.active`）短路隔离、扣盾与穿盾减半（`damageReduction=0.5`）公式完全一致，不改坏原有行为 |

## 测试

- 语法检查：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` — 1371 个 `.gd`，0 个问题。
- 本机专项（临时 HOME、`--audio-driver Dummy`、跑前 `pgrep -x Godot` 确认 0 个 ≤4）：
  - `xiyou_tianqi_runeword_sigs` 46/46（含新增 T749 三组断言）
  - `xiyou_alien_affix` 2184/2184（含西游原版 `battle.lifelink` 参照）
  - `xiyou_alien_battle` 335/335
  - `xiyou_determinism` 372/372
  - `xiyou_shield` 565/565
  - `xiyou_shield_ledger` 232/232
  - `xiyou_stunned_turn` 59/59（含 `gate.lifelink`）
  - `xiyou_tianqi_alien_affix` 37/37
  - `xiyou_tianqi_trumpet` 161/161（含 `cavalry.alien.lifelink`）
- 反向验证：`python3 03_再刷重制_Godot/07_开发环境/反向验证.py` 将 `_shield_loss` 临时注入回退为直接 `b.shield -= take`，`xiyou_tianqi_runeword_sigs` 稳定拦截（咬住了）并自动还原。
- 工具快速回归：`python3 03_再刷重制_Godot/07_开发环境/工具回归.py` 24/24 全过；`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` 通过（102 个脚本、1087 个函数）。
- 量数回归：`git grep -nE 'lifelink|xalien_life|alien_gear|XTianqiAlienGear' -- '03_再刷重制_Godot/01_Godot工程/tests/virtual_player/'` 零命中，现存虚拟玩家基准队均不穿连命装，本单仅改 `_shield_loss` 对现存量数基准结构性零漂移；另实跑 `t680_runeword_ablation`（`all_on`、A/D 档、32 层、war 线、2 种子、5 回合上限，临时 HOME、`--audio-driver Dummy`）：A 档 0/2（0.0%，回合中位数 5）、D 档 1/2（50.0%，回合中位数 4，胜场中位数 3，与 12-06 T728 旧日志差异来自 `fb2292153..27babb607` 期间已并入 `main` 的非本单改动）。
- 云端选测：<https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48101440302> 通过（提交 `0d779d445`，基准 `4866692fa`，48 个场景、3 片全过，最长一片 6.3 分钟）。

## 本分支提交

- 7fb9762ef T749：连命词缀扣盾改走统一 absorb_shield 来源钩子＋坚不可摧与西游档隔离回归断言
- 0d779d445 Merge remote-tracking branch 'github/main' into luiluu/t749
