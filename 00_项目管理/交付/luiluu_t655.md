# 交付：luiluu/t655

- 车道／工作者：T655 米拉终焉王权改甲（小A，Hydrogen＋high，P7）
- 依赖：从本地 `main` `4e371fb95`（含 T644 `dev.995`）切出；只改天启篇，西游档零改动。
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【小A·T655·未经审查】天启篇米拉被动「终焉王权」改甲：黑龙形态目标三减益每种 +5%（最多 +15%）（dev.待定）

- 依据：Kyo 12-01 事项 125 选「甲，每种 +5% 最多 +15%」；设计仓 `重制设定/天启篇_米拉_终焉王权替代方案_v0.1.md`（`46be03de`）第三节（甲）、第五节。只管天启篇，西游档零改动（`XTianqiSkills.cards_on()` 守卫）。不量数，幅度并进 T643 K-C 实测。
- 玩家可见：天启篇米拉 70 级三阶被动「终焉王权」效果改为「黑龙形态下，目标每带一种物防崩解、魔防崩解、敏捷下降，你对它的伤害 +5%（最多 +15%）」（文字按 D276 待换家交 cc 审）。
- 改动明细：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/skill_rework.json`（10164 行）：`desc` 改甲，补 `note_sub` 剥离原版 `Skills.json` 无 `\c[1]` 的旧效果行（「黑龙专属攻击伤害×2；米拉专属攻击结算伤害×2」），避免天启篇说明卡串出原版文案。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/mira.gd`：
    - `tq_battle_start`（`mira.gd:353`）：移除原修改 `a.warmups[10151]` 的准备回合代码（T644 已改为 `prep`），保留 `XTianqiSkills.cards_on()` 守卫空入口免断调用方。
    - 新增常量 `DEBUFF_PDEF := 2593`、`DEBUFF_MDEF := 2594`、`DEBUFF_AGI_PARAM := 6`、`SOVEREIGNTY_PCT := 5` 及计数函数 `tq_sovereignty_kinds(b)`（`mira.gd:359`）：统计目标身上状态 2593（灼鳞·物防崩解）、状态 2594（王焰·魔防崩解）、敏捷减益（`buffs[6] < 0`，引擎里 10150 天坠翼击效果码 32 参数 6 经 `add_debuff_effect`／`sequence_buff` 写入 `buffs[6]`）的种数（0～3；敏捷减益多层叠加仍算 1 种，无关减益与敏捷增益不计数）。
    - `tq_ops`（`mira.gd:373`）：入口加 `XTianqiSkills.cards_on()` 与 `not XBattleLogic.is_item(item)` 守卫；黑龙形态且三阶学会 10164（`dragon(a) and has(a, 10164, 3)`）且 `kinds > 0` 时，追加 `{"op": "mul", "field": "finalMultiplier", "value": float(100 + SOVEREIGNTY_PCT * kinds) / 100.0}`（1.05／1.10／1.15，与禁忌 10166 叠乘为 1.265）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/damage_ledger.json`（`module.tianqi_modules` 行）：同步说明，明确登记米拉禁忌 10166 与 T655 终焉王权 10164 乘 `finalMultiplier`（该行本身为 `status: "allowed"`，运行期总账守卫零违规）。
- 测试与验证：
  - 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_t655.tscn`（`xiyou_tianqi_t655.gd`＋`.gd.uid`）：20/20 通过（卡面 spec/note/`XHelpCard.content` 渲染、`tq_battle_start` 不动预热、0/1/2/3 种减益与 10150 天坠翼击实打施加 `buffs[6]<0`、敏捷叠层不重复计、无关减益与敏捷增益忽略、真实 `XDamage.calculate` 比例 1.05/1.10/1.15 与禁忌叠乘 1.265、人形/未学/物品/关 `cards_on` 守卫、伤害账本零违规、西游档卡面与 `XNumberBoost` ×2 零改动）。
  - 本地回归：`xiyou_mira_battle.tscn` 292/292、`xiyou_tianqi_t644.tscn` 44/44、`发行空壳.py check` 退出码 0（94 脚本、942 函数全通过）。
  - 云端选测（提交 `2db3e05fb3`，基准 `4e371fb95d`，37 个场景、7 片，含 `xiyou_tianqi_t655`、`xiyou_tianqi_t644`、`xiyou_tianqi_ledger`、`xiyou_tianqi_skills`、`xiyou_mira_battle`、`xiyou_event_compare*` 等）：全部通过，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46751413302 。
  - 数据校验备注：`天启篇数据校验.py` 与 `测试天启篇数据校验.py` 中，本单改动项（`skill_rework.json` 10164、`damage_ledger.json`）规则自检全部通过；整表报 1 项既有 `main` 问题（T641 与 T644 合并后 `rules.single_hit_cap_pending` 仍留着已不超上限的 `10151`），属本单范围外未改动。

## 交接板

- 下一步：
  - 本单玩家可见卡面文字由小A 执行，按 D276 换家交 cc 审；代码按核查矩阵换家交 cc 核。
  - T643（K-C 实测）把米拉终焉王权（最多 ×1.15，连禁忌 ×1.265）并入实测量数。
- 用户试玩说明：天启篇米拉三阶 70 级被动「终焉王权」改为黑龙形态下目标每带一种物防崩解、魔防崩解、敏捷下降伤害 +5%（最多 +15%）。
- 需要用户决定：无（Kyo 12-01 事项 125 已选甲、每种 +5% 最多 +15%）。

## 进度账

- 无（天启篇技能卡专项改型，量数并进 T643）

## 可优化（流程／工具／效率）

- 建议：清理 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/skill_rework.json` 中 `rules.single_hit_cap_pending` 的 `"10151"`（T644 降完后 10151 单段已不超上限，`main` 上 `天启篇数据校验.py` 与 `测试天启篇数据校验.py` 的 2 个真表用例因此失败；可由总装顺手或归 T643 K-C 一并清）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XMira.tq_battle_start` | 2 处（生产 1 处＋本单专项 1 处；同名他类另有 `XRaven`/`XGuyu` 共 3 处；`git grep -n -E '(^\|[^[:alnum:]_])tq_battle_start[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 2 处逐处结论：① `modes/xiyou/core/tianqi_modules.gd:17`（`XTianqiModules.battle_start`）：签名与返回值（void）不变，T644 已去 10151 开战预热，空入口安全且保留 `cards_on` 守卫；② `tests/xiyou_tianqi_t655.gd:101`：专项验证不再改写 `warmups[10151]`。 |
| `XMira.tq_ops` | 1 处生产调用＋本单专项 20 处断言（同名他类另有 `XLiuying`/`XSukuna`/`XBlackFlash` 等；`git grep -n -E '(^\|[^[:alnum:]_])tq_ops[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 1 处逐处结论：`modes/xiyou/core/tianqi_modules.gd:25`（`XTianqiModules.damage_ops`）：签名、返回操作数组格式与 `finalMultiplier` 账本归属（`module.tianqi_modules`）不变；入口补 `cards_on()` 与非物品守卫，西游档及非黑龙／未学 10164 零影响，云端选测 37 场景全过。 |

## 本分支提交

- `2db3e05fb` T655 米拉终焉王权 10164 改甲：黑龙形态目标三减益每种 +5%（最多 +15%）
