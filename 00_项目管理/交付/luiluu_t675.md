# 交付：luiluu/t675

- 车道／工作者：T675（2K 符文之语核心）／小A（Gemini 4 Neon + high，P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-03 【小A·未经审查】T675 天启篇符文之语核心 2K：九.6 甲单乘＋符石过渡＋全员 158 角色矩阵（dev.待定）

- 玩家可见：天启篇启用新版 36 条三档符文之语（一档 6 层起 3 颗、二档 16 层起 5 颗、三档 26 层起 6 颗，每人默认最靠前一条生效，不限武器小类、覆盖保留防具栏），伤害／治疗／掩护按独立乘区生效（三档常规／单体／大招／治疗／掩护 +15%，群攻 +12%，普攻／追击 +20%）；符石 280～305 仅作符文配方材料，不再附带固定属性，老档已镶嵌的旧符石属性与旧模板特效自动读时剥离、不改写存档。原版西游档完全不变。
- 核心实现：
  - 新增数据表 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/runewords.json`：三档共 36 条配方（武器 21、防具 15，全整数 `pct`），规范化原版 `Runewords.json` 材料序列（替换 `扉页` 非符石材料 `182` 为 `281`，调整 `26 石心` 顺序避免与 `21 铜墙铁壁` 后缀碰撞），零重名、零同部位前缀／后缀碰撞；第 2 轮按预算稿 v0.16 六.5 第一步放宽 `normal` 覆盖「常规／爆发／变招」，全部 `pct` 保持九.6 甲起点整数不动。
  - 新增核心脚本 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_runewords.gd`（`XTianqiRunewords`）：
    - 三道静态回退开关（`O-待定`）：`ENABLED := true`、`STANDALONE := true`、`STONE_TRANSITION := true`，全部受 `XTianqi.active` 守卫。回退边界说明（P3-4）：`ENABLED = false` 回退后，2K 期间做成的符文装备按名字只恢复原版模板八项（原版模板的特性、备注、元素增幅不回流）；2K 期间镶嵌的符石固定属性会按镶嵌历史重算恢复，297 精准的命中 +1% 不回流。
    - 配方与合成钩子：`recipes_for`（按最高到达层变量 20 过滤未开放档位：6 层一档、16 层二档、26 层三档，老档已做成不收回，另含 192 条原版外观配方）、`match_recipe`（有效配方优先）、`can_grow`（有效配方不被外观配方截留）、`apply_crafted`（仅写 `runewordName`/`runewords`/`_rw_clean` 与改名，不合入原版模板属性／特性／备注）。
    - 一人一条与选条接口：`equipped_runewords`、`set_active_slot`（存 `a.zhenqi["runeword_slot"]`）、`active_slot`、`active_of`、`team_active_signatures`（全队唯一招牌去重，供 T680 2L～2O 接线；装备页切换 UI 不归本单）。老档兼容说明（P3-5）：36 条沿用原版编号，`recipe_of_gear` 按编号识别，老档里原版做成的同号符文之语（如原版 1 颗的 44 曜日）读档后直接生效新数段，不核对新配方颗数、材料与武器类别。
    - 九.6 甲独立乘区：`matches_skill` 只认带 `stypeId` 的技能、不认道具（回血／回蓝药及技能同号道具均不吃数段），`heal` 仅认 HP 治疗（排除 `dmg_type == 4` 回蓝）；`attack_mult`（`single`/`aoe`/`normal`/`ult`/`basic`/`followup`/`dot`）、`heal_mult`、`guard_mult`（防御状态 `is_guard` 与替队友挡 `substitute_for` 两者都算）、`shield_mult`、`debuff_rate_add`。
    - 老档过渡读时视图：`views(list)` 剥离老档 `297 符石:精准` 的 `xparam` 与原版符文模板的 `traits`/`note`/`yep`（兼容 `XTianqiOrbs.sword_mult`），暂存 `_rw_legacy_params` 供 `tianqi_gear.gd` 扣减，同时在瞬时统计视图上抹去 `runewords`/`runewordName`，使 `tianqi_ledger.gd` 无须改动桶归属即可把底装归回正确桶且无负值残差。
  - 瘦钩子接线：`modes/xiyou/core/runewords.gd`、`modes/xiyou/core/gear_upgrade.gd`（符石 280～305 跳过固定属性写入并记 `"no_stat": true`）、`modes/xiyou/core/tianqi_gear.gd`（`stat_list` 接入 `views`，`runeword_params` 归零，`upgrade_fixed`/`_compute_core` 剥离老档符石与旧模板残差）、`modes/xiyou/battle/battle_logic.gd`（`_invoke_normal` 记替队友挡状态 `_substituting` 并提供 `is_substituting`，反击清零、结束后栈式恢复）、`modes/xiyou/core/damage.gd`（`_calculate` 独立乘入 `rw_mult`/`rw_guard`，天启篇明细追加 `row["runeword"]`/`row["runewordGuard"]` 并传入 `XTianqiLedger.pools`，`_healing` 独立乘入 `heal_mult`）、`modes/xiyou/core/tianqi_ledger.gd`（`pools` 新增 `rw_mult`/`rw_guard` 默认参数并记入 `residual.runewordMultiplier`/`residual.runewordGuardMultiplier`）。
  - 数据校验：`03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 与 `测试天启篇数据校验.py` 新增 `runewords.json` 规则与 4 条单测。
- 顺手修了主线已有的测试隔离问题与 2K 旧模板测试适配：
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_gem_power.gd` 的 `_damage(s, g)` 复用同一 `XState`，第 1 战（`dmg_cap_on`）结束后 1 号位技能 1 熟练度升至 1 级（伤害 ×1.30），导致第 2 战（`dmg_cap_off`）必然不相等（`[[40.0,19.0],[40.0,24.0]]`，即使 `XTianqiRunewords.ENABLED = false` 在主线亦必败）。按协调者批复，仅在测试辅助函数 `_damage(s, g)` 内每战前清理 `a.mastery_levels.erase(1)` 与 `a.mastery_uses.erase(1)`，不改任何游戏本体代码；修后 `xiyou_tianqi_gem_power.tscn` 59/59 全通过。
  - 将 `xiyou_tianqi_gear_params.gd`、`xiyou_tianqi_gem_power.gd` 与 `xiyou_t530_ledger_core.gd`（`t6_combo3`、`t12_cat_sword_runeword_doubled`）中专测 2K 前旧符文模板参数／归桶的旧断言用 `XTianqiRunewords.ENABLED = false` 隔离至回退路径（`xiyou_t530_ledger_core.tscn` 59/59 全通过）。
- 全角色矩阵与基准实打（详表与六.5 例外候选卡见 [T675_符文之语全角色矩阵报告.md](../归档/交付截图/luiluu_t675/T675_符文之语全角色矩阵报告.md)）：
  - 矩阵探针 `tests/virtual_player/t675_runeword_matrix_probe.gd` 覆盖全 158 名天启篇可玩角色 × 6 层段 × 3 种子（0 脚本报错）：轮 1 毕业档 149/158 过线；轮 2（放宽 `normal` 覆盖常规／爆发／变招、零调数）**毕业档 156/158（98.7%）过线、段五 157/158（99.4%）过线**；`179 流萤`（8.04%）、`180 五条悟`（8.67%）、`176 屠苏`（`arm`/`body` 15.00% 过线，`support` 7.50% 分列）均过线；旧规则（2K 关、CAP_NINE 旧顶下）152/158 为 0.00%、6 人绕顶暴涨 25%～30%，支撑 T536 拆旧顶。
  - D271 基准队对照 `tests/virtual_player/t675_runeword_bench.gd`（A/B/C/D 四档 × 32～33 层 `war` 线 × 3 种子，共 48 场，0 事件中止）：D 档 32 层保持 3/3 胜、回合中位数 7.0→5.0 且 s2 阵亡 1→0；C 档 32 层 s2 胜场 14→13；A 档 32 层均阵亡 2.33→1.33、s2 残血 106.7%→23.9%。
- 本地验证（返修提交 `591461e11` 后复跑）：
  - `xiyou_tianqi_runewords.tscn` 35/35、`xiyou_runewords.tscn` 23/23、`xiyou_tianqi_gem_power.tscn` 59/59、`xiyou_tianqi_gear_params.tscn` 38/38、`xiyou_t530_ledger_core.tscn` 59/59、`xiyou_tianqi_ledger.tscn` 83/83（初版 `f99c977ce` 另跑 `xiyou_equipment.tscn` 1254/1254、`xiyou_tianqi_suit_template.tscn` 48/48、`xiyou_tianqi_t532_elem_final.tscn` 12/12）。
  - `天启篇数据校验.py` 全部通过、`测试天启篇数据校验.py` 204/204 OK、`发行空壳.py check` 通过（100 个脚本，1007 个函数都有）、`天启篇存档登记.py` 通过。
- 云端选测：运行完成（424 个场景、16 片，最长一片 16.6 分钟，提交 `591461e113`），**421/424 通过**；仅 3 个存读档全等场景各差 1 条（`xiyou_floor_run.tscn` 272/273 `f1_load_state_same`、`xiyou_floor_run_b.tscn` 331/332 `f13_load_state_same`、`xiyou_floor_run_c.tscn` 559/560 `f21_load_state_same`），**与 T675 无关**——系主线既有时间炸弹：今日 2026-12-04 冠军庆典（`modes/xiyou/core/fest.gd:16-20`，`START=2026-11-16`、`DAYS=15`、`GRACE_DAYS=3`）收尾期刚满，`modes/xiyou/core/fest_reward.gd:232-259` `after_load → convert_leftover` 在 `ended()=true` 后首次调用 `XFest.coins(s)` → `XFest.data(s)`（`fest.gd:98-103`），读档时往无活动数据的存档 `s.flags` 写入空的 `"fest_champion":{}` 导致存读档前后字符串不等（按规矩未越权改 `fest.gd`/`fest_reward.gd`，请总装／协调者另派单修主线）。运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47232975098（上轮提交 `c43490bca5` 173/173 全过：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47207948462）

## 交接板

- 下一步：
  - T680（2L～2O）基于 `XTianqiRunewords.active_of`／`team_active_signatures` 接入 36 条符文之语招牌战斗逻辑，并在装备页补选条 UI 调用 `set_active_slot`。
  - T536 可基于本单 2K 单乘与矩阵报告（旧顶下 152/158 为 0%、2K 后 156/158 过 8% 线且读时视图不污染 `tianqi_ledger.gd`）推进拆旧合用顶。
- 用户试玩说明：天启篇 6／16／26 层起按最高到达层逐档开放三档共 36 条新版符文之语（老档已做成的不收回），穿戴后默认生效最靠前一条、不挤占原有词条封顶，符石 280～305 改为纯配方材料；老存档直接兼容读取。
- 需要用户决定：
  - **T675 六.5 例外候选卡（105 三哥 7.94%、158 炮姐 7.93%）**：已按协调者批复停在轮 2、不开轮 3，完整六块决策卡见 [T675_符文之语全角色矩阵报告.md](../归档/交付截图/luiluu_t675/T675_符文之语全角色矩阵报告.md) 第三节——请 Kyo 拍板选 **A（推荐：两人列例外、维持三档 ×1.15）** 或 **B（三档 15%→16%，全员 158/158 过线）**。
  - **老档同号符文之语读法知会（核查 P3-5）**：36 条新版符文之语沿用原版编号，老档里按原版做成的同号符文之语（例如原版 1 颗的 44 曜日）读档后直接生效新数段，不核对新配方颗数、材料与武器小类（老档已做成不收回）。默认按此读法，若 Kyo 希望改为按新配方颗数／材料复核再生效可另派小单。

## 要登记的 O 号

| 编号 | 位置与开关 | 原版做法 | 改进内容 | 依据 | 回退方式 | 提出者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `modes/xiyou/core/tianqi_runewords.gd` `XTianqiRunewords.ENABLED`、`XTianqiRunewords.STANDALONE`、`XTianqiRunewords.STONE_TRANSITION` | 天启篇沿用原版 228 条符文之语模板（属性／特性／备注直接并入装备，进九线词条池被合用顶吃掉）且符石 280～305 附带固定属性／xparam | 天启篇启用 36 条三档（6／16／26 层起）符文之语核心与九.6 甲独立乘区（攻／治疗／掩护单乘，不进词条池；掩护认防御与替队友挡；只认技能不认道具、回蓝不算治疗），符石 280～305 转为纯配方材料且老档读时剥离不改原档；西游档零改动。注：回退 `ENABLED = false` 后，2K 期间做成的符文装备只恢复原版模板八项（原版模板特性／备注／元素增幅不回流），2K 期间镶的符石固定属性恢复（297 精准的命中 +1% 不回流） | 养成方案 v0.3 第三节第 2 条＋预算稿 v0.16 六.3／六.5／九.6 甲＋D290（Kyo 12-03 事项 73，T675） | `XTianqiRunewords.ENABLED = false`（整体回退）；`XTianqiRunewords.STANDALONE = false`（仅关九.6 甲单乘）；`XTianqiRunewords.STONE_TRANSITION = false`（仅恢复符石固定属性） | 小A（T675） | 保留 |

## 进度账

- 天启篇养成线二期 2K（符文之语核心：九.6 甲单乘＋符石过渡＋全角色矩阵）：0% → 100%，依据：36 条新表、核心引擎、分档按层解锁、老档剥离、六处瘦钩子、35 项新专项、全 158 角色矩阵与 D271 四档实打对照全部完成（招牌留 T680，切换 UI 留装备页单）。

## 可优化（流程／工具／效率）

- 已做：顺手修复 `tests/xiyou_tianqi_gem_power.gd` 中 `_damage(s, g)` 跨战污染技能 1 熟练度的测试隔离缺陷（仅改测试文件 2 行，可随时回退），避免改 `tianqi_gear.gd` 的车道触发云端选测误红。
- 建议：尽快另派小单修复 `modes/xiyou/core/fest_reward.gd:238-241`（`convert_leftover` 在 2026-12-04 庆典收尾期结束后调用 `XFest.coins(s)` 触发 `XFest.data(s)` 往 `s.flags` 写入空的 `"fest_champion":{}`，应先检查 `s.flags.get(XFest.FLAG_KEY)` 不存在时直接返回 `[0, 0]`），避免全仓所有触及 `xiyou_floor_run*.tscn` 的云端选测误红。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XRunewords._recipes` | 3 处（`git grep -nE '[^[:alnum:]_]_recipes[[:space:]]*\(' -- '*.gd'`；类外 0 处） | 调用方 2 处逐处结论：仅 `runewords.gd` 内部 `match_recipe`/`can_grow`/`all_names` 等调用；`XTianqiRunewords.on()` 为真时返回天启 36 条＋192 外观配方，西游档／开关关走原逻辑不变。 |
| `XRunewords.match_recipe` | 8 处（`git grep -nE '[^[:alnum:]_]match_recipe[[:space:]]*\(' -- '*.gd'`；类限定 `XRunewords.match_recipe` 5 处） | 调用方 5 处逐处结论：调用方在 `runewords.gd`、`tianqi_runewords.gd` 及 `xiyou_runewords.gd`/`xiyou_tianqi_runewords.gd`；天启篇优先匹配 36 条有效配方，西游档原样。 |
| `XRunewords.can_grow` | 7 处（`git grep -nE '[^[:alnum:]_]can_grow[[:space:]]*\(' -- '*.gd'`；类限定 4 处） | 调用方 4 处逐处结论：调用方在 `runewords.gd` 与测试；天启篇仅当可长成更长 36 条有效配方时才延迟触发，不被 192 条外观配方卡死；西游档原样。 |
| `XRunewords.decide` | 103 处（`git grep -nE '[^[:alnum:]_]decide[[:space:]]*\(' -- '*.gd'`；类限定 `XRunewords.decide` 10 处） | 调用方 10 处逐处结论：均在 `runewords.gd`、镶嵌界面与符文专项；天启篇按有效配方最长优先＋`only_active` 续长判断，返回值结构不变，西游档原样。 |
| `XRunewords.check` | 13702 处（`git grep -nE '[^[:alnum:]_]check[[:space:]]*\(' -- '*.gd'`；类限定 `XRunewords.check` 8 处） | 调用方 8 处逐处结论：均在 `gear_upgrade.gd`、商店／合成与符文专项；天启篇委托 `XTianqiRunewords.apply_crafted` 仅写名与 id、不合入旧模板，返回值与签名不变，西游档原样。 |
| `XGearUpgrade.apply_effects` | 13 处（`git grep -nE '[^[:alnum:]_]apply_effects[[:space:]]*\(' -- '*.gd'`；类限定 10 处） | 调用方 10 处逐处结论：调用方为镶嵌界面、测试与工具；仅在 `XTianqiRunewords.skip_stone_effects` 为真（天启篇＋280～305 符石）时跳过 `param`/`xparam` 写入并记 `no_stat`，仍照旧耗孔、加 `boostCount` 并触发 `XRunewords.check`，其余宝石与西游档零改动。 |
| `XTianqiGear.stat_list` | 23 处（`git grep -nE '[^[:alnum:]_]stat_list[[:space:]]*\(' -- '*.gd'`；类限定 22 处） | 调用方 22 处逐处结论：调用方为角色属性／被动／总账／词条统计；新增 `XTianqiRunewords.views(list)` 仅返回读时不改原件的浅拷贝视图，剥离老档 297 `xparam` 与旧模板 `traits`/`note`/`yep` 并清除视图上 `runewords`/`runewordName`，已过 `xiyou_tianqi_ledger` 83/83、`xiyou_t530_ledger_core` 59/59 与 `xiyou_tianqi_gear_params` 38/38。 |
| `XTianqiGear.runeword_params` | 6 处（`git grep -nE '[^[:alnum:]_]runeword_params[[:space:]]*\(' -- '*.gd'`；类限定 3 处） | 调用方 3 处逐处结论：调用方在 `tianqi_gear.gd` 与 `xiyou_tianqi_gear_params.gd`；天启 2K 开时符文之语不再通过装备八项加值故返回 8 项零数组，关开关或西游档原样。 |
| `XTianqiGear.orb_fixed` | 2 处（`git grep -nE '[^[:alnum:]_]orb_fixed[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：未改函数体，仅在紧邻下方 `upgrade_fixed` 顶部加注释触发 diff 上下文，行为零变化。 |
| `XTianqiGear.upgrade_fixed` | 7 处（`git grep -nE '[^[:alnum:]_]upgrade_fixed[[:space:]]*\(' -- '*.gd'`；类限定 4 处） | 调用方 4 处逐处结论：调用方在 `tianqi_gear.gd`、`tianqi_gem_power.gd` 与测试；保持原返回键 `fixed`/`random` 并新增只读键 `stripped` 供 `_compute_core` 扣减老档符石固定属性，不影响普通宝石与光耀度计算（`xiyou_tianqi_gem_power` 59/59）。 |
| `XTianqiGear._compute_core` | 2 处（`git grep -nE '[^[:alnum:]_]_compute_core[[:space:]]*\(' -- '*.gd'`；类内私有） | 调用方 1 处逐处结论：仅 `tianqi_gear.gd` 内部 `effective_params` 调用；在 `resid` 扣除 `up_strip` 与 `leg_rw`，防止老档旧符石／旧模板参数经残差通道回流，新装备与西游档无影响。 |
| `XDamage._calculate` | 2 处（`git grep -nE '[^[:alnum:]_]_calculate[[:space:]]*\(' -- '*.gd'`；类内私有） | 调用方 1 处逐处结论：仅 `damage.gd` 内部 `calculate` 调用；在 `gross` 独立乘入 `rw_mult`/`rw_guard`（`guard_mult` 传 `options` 认防御与替队友挡），仅在 `XTianqi.active(XState.current)` 下向明细加 `row["runeword"]`/`row["runewordGuard"]` 并传入 `XTianqiLedger.pools`，西游档零变化（`xiyou_equipment` 1254/1254）。 |
| `XDamage._healing` | 5 处（`git grep -nE '[^[:alnum:]_]_healing[[:space:]]*\(' -- '*.gd'`；类限定 3 处） | 调用方 3 处逐处结论：均在 `damage.gd` 内部；仅在天启篇且 `value < 0`、`a is XActor` 时乘 `XTianqiRunewords.heal_mult(a, item)`（只认带 `stypeId` 的 HP 治疗技能，不认道具与回蓝），开关关或西游档恒 1.0。 |
| `XBattleLogic._counter_attack` | 5 处（`git grep -nE '[^[:alnum:]_]_counter_attack[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：均在 `battle_logic.gd` 内部反击流程；仅栈式暂清并恢复 `_substituting = null`，确保反击结算不会误吃上层替队友挡标记，西游档零影响。 |
| `XBattleLogic._invoke_normal` | 9 处（`git grep -nE '[^[:alnum:]_]_invoke_normal[[:space:]]*\(' -- '*.gd'`） | 调用方 8 处逐处结论：在 `battle_logic.gd` 与测试；仅在 `substitute_for` 换人时栈式记录 `_substituting = tt` 并在两处返回路径前恢复 `prev_sub`，只供 `XTianqiRunewords.guard_mult` 查询，西游档零影响。 |
| `XBattleLogic.is_substituting` | 3 处（`git grep -nE '[^[:alnum:]_]is_substituting[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：新增只读查询，仅 `tianqi_runewords.gd` 与 `xiyou_tianqi_runewords.gd` 调用，无副作用。 |
| `XTianqiLedger.pools` | 2 处（`git grep -nE '[^[:alnum:]_]pools[[:space:]]*\(' -- '*.gd'`） | 调用方 1 处逐处结论：仅 `damage.gd` 调用；新增 `rw_mult: float = 1.0`、`rw_guard: float = 1.0` 默认参数并在 `residual` 增加 `runewordMultiplier`/`runewordGuardMultiplier`，向后兼容且仅天启篇 `detail_on()` 生效，已过 `xiyou_tianqi_ledger` 83/83 与 `xiyou_t530_ledger_core` 59/59。 |

## 数值报告：逐种子分布

### 1. 全 158 角色毕业档（31～36 层）第 2 轮逐种子分布（全部 158 人计入，0 剔除）

| 种子 | 过线人数（≥8%） | 均值 | 中位数 | 最小～最大 | 标准差 | 剔除没有、为什么 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 157/158 | 13.50% | 14.31% | 7.93%～20.00% | 2.60% | 没剔除，全部计入 |
| 2 | 156/158 | 13.48% | 14.32% | 7.92%～20.00% | 2.62% | 没剔除，全部计入 |
| 3 | 157/158 | 13.49% | 14.28% | 7.93%～20.00% | 2.61% | 没剔除，全部计入 |
| 三种子中位数汇总 | 156/158 | 13.49% | 14.31% | 7.93%～20.00% | 2.62% | 没剔除，全部计入 |

> 注：全部 158 名角色计入，0 剔除（完整 158 人 × 6 层段 × 3 种子逐行明细见 `00_项目管理/归档/交付截图/luiluu_t675/T675_符文之语全角色矩阵报告.md`）。

### 2. D271 四档基准队 32～33 层 `war` 线逐种子对照（共 48 场，0 事件中止，全部计入）

| 模板/层 | 模式 | 种子 1（胜负/回合/残血） | 种子 2（胜负/回合/残血） | 种子 3（胜负/回合/残血） | 胜率 | 回合中位数 | 剔除没有、为什么 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A / 32 | off | 超时/25/51.1% | 负/25/106.7% | 超时/25/118.9% | 0/3 (0.0%) | 25.0 | 没剔除（0 事件中止） |
| A / 32 | on | 超时/25/36.2% | 超时/25/23.9% | 超时/25/111.9% | 0/3 (0.0%) | 25.0 | 没剔除（0 事件中止） |
| A / 33 | off | 负/11/77.6% | 胜/12/0.0% | 胜/17/0.0% | 2/3 (66.7%) | 12.0 | 没剔除（0 事件中止） |
| A / 33 | on | 负/11/67.8% | 胜/12/0.0% | 胜/17/0.0% | 2/3 (66.7%) | 12.0 | 没剔除（0 事件中止） |
| B / 32 | off | 负/18/136.0% | 超时/25/18.6% | 负/17/136.0% | 0/3 (0.0%) | 18.0 | 没剔除（0 事件中止） |
| B / 32 | on | 负/18/136.0% | 超时/25/199.0% | 负/24/135.5% | 0/3 (0.0%) | 24.0 | 没剔除（0 事件中止） |
| B / 33 | off | 胜/13/0.0% | 负/13/64.3% | 超时/25/130.8% | 1/3 (33.3%) | 13.0 | 没剔除（0 事件中止） |
| B / 33 | on | 胜/13/0.0% | 负/15/61.4% | 超时/25/130.8% | 1/3 (33.3%) | 15.0 | 没剔除（0 事件中止） |
| C / 32 | off | 负/10/226.4% | 胜/14/0.0% | 胜/7/0.0% | 2/3 (66.7%) | 10.0 | 没剔除（0 事件中止） |
| C / 32 | on | 负/10/226.4% | 胜/13/0.0% | 胜/7/0.0% | 2/3 (66.7%) | 10.0 | 没剔除（0 事件中止） |
| C / 33 | off | 胜/7/0.0% | 胜/2/0.0% | 胜/5/0.0% | 3/3 (100.0%) | 5.0 | 没剔除（0 事件中止） |
| C / 33 | on | 胜/7/0.0% | 胜/2/0.0% | 胜/5/0.0% | 3/3 (100.0%) | 5.0 | 没剔除（0 事件中止） |
| D / 32 | off | 胜/7/0.0% | 胜/14/0.0% | 胜/3/0.0% | 3/3 (100.0%) | 7.0 | 没剔除（0 事件中止） |
| D / 32 | on | 胜/5/0.0% | 胜/13/0.0% | 胜/3/0.0% | 3/3 (100.0%) | 5.0 | 没剔除（0 事件中止） |
| D / 33 | off | 胜/2/0.0% | 胜/3/0.0% | 胜/1/0.0% | 3/3 (100.0%) | 2.0 | 没剔除（0 事件中止） |
| D / 33 | on | 胜/2/0.0% | 胜/3/0.0% | 胜/1/0.0% | 3/3 (100.0%) | 2.0 | 没剔除（0 事件中止） |

## 本分支提交

- `f99c977ce` T675：天启篇符文之语核心 2K（九.6 甲单乘＋符石过渡＋全员 158 角色矩阵）
- `c43490bca` T675：适配 xiyou_t530_ledger_core 2K 前旧符文模板回退路径测试（59/59）
- `c81bcd302` T675：交付单补云端选测 run 47207948462 并标可合并
- `591461e11` T675 返修：O-待定、分档按层解锁、替队友挡掩护、禁道具与回蓝、pools 补记
- （本提交）T675 返修：交付单补核查修改项、要登记的 O 号与云端选测 run 47232975098
