# 交付：luiluu/t731

- 车道／工作者：T731 西游档狂妄扬名被影子清掉修复／cc 车道（Sonnet＋medium，照天启篇已核修法移植）
- 状态：可合并

## 变更记录草稿

## 2026-12-06 【cc·T731·未经审查】西游档狂妄扬名不再被公式预估清掉（dev.待定）

- 依据：D318（Kyo 点名改西游档）。T678 查出公式预估（AI 估伤、技能卡预估）会把出手者克隆成影子，`XHubris.active_bonus` 比对不上就删掉真身的扬名；天启篇已用 `XHubris.SHADOW_KEEP` 修，西游档当时未动。
- 改动：`modes/xiyou/core/hubris.gd` 新增独立开关 `SHADOW_KEEP_XIYOU`（默认 true），`_shadow` 按存档档位分别读 `SHADOW_KEEP`／`SHADOW_KEEP_XIYOU`；西游档影子只读、不删真身扬名。关开关回原行为。天启篇行为不变。
- 专项：`tests/xiyou_t731_hubris_shadow.tscn` 3/3（西游档预估后扬名保留；天启篇开关关不影响西游档；西游档开关关则被清）；`xiyou_t678_growth_artifacts` 25/25 不回归。
- 玩家可见：修复了穿着狂妄或杰作无我时，战斗中的伤害预估会让「扬名」增益莫名消失的问题。

## 交接板

- 下一步：无
- 用户试玩说明：同上「玩家可见」，进下个西游档补丁（推送由 Kyo 点名）
- 需要用户决定：无

## 进度账

- 无

## 可优化（流程／工具／效率）

- 优化登记草稿：O-711 的「西游档照旧」改为「西游档由 `XHubris.SHADOW_KEEP_XIYOU` 独立开关控制，T731 起默认同修」，回退开关补 `XHubris.SHADOW_KEEP_XIYOU = false`（总装合并时改 `优化登记.md`，本车道不动共用文档）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处 | 逐处结论 |
| --- | --- | --- |
| `XHubris._shadow`／`active_bonus` | `active_bonus` 20 处、`_shadow` 10 处（自检粗数；`git grep -nE 'active_bonus\(' -- '*.gd'`）；调用方照旧读倍率 | 调用方 N 处逐处结论：只在公式预估影子（不在出战名单的角色）上改为只读；出战真身路径不变；新开关 `SHADOW_KEEP_XIYOU` 关即回旧行为 |

## 云端选测

云端选测（19 场景）通过：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47690481925
（首轮 47689260563 因 `_shadow` 对说明卡测试的假战斗对象取 `actors` 报错、xiyou_growth_help 失败，已在 3eeb7e4a52 修，本地 growth_help 101/101、heartsteel 676/676。）

## 本分支提交

- edfa4e59ad 西游档开关＋专项＋交付单
- 3eeb7e4a52 `_shadow` 对没有出战名单的假战斗对象不判影子
