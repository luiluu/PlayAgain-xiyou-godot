# 交付：luiluu/t767

- 车道／工作者：T767（利姆露徐凤年说明卡补伤害公式）／小A（Gemini 4 Neon + high，P8）
- 状态：可合并
- 依据：Kyo 12-09「利姆露和徐凤年是确定的」；T765 两人专项结论（`rimuru.gd` 未写伤害行且「｜」拼行致消耗行重复；`xufeng.gd` T586 按当时文字审 P2-2 刻意不写并在 `tests/xiyou_xufeng_t586.gd` 与 `tests/xiyou_xufeng_rework.gd` 锁死）；公共规矩 v1.8＋附则 A。

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T767 利姆露 6 招与徐凤年 5 主动说明卡补动态伤害公式、拆行去重消耗并更新专项断言（dev.待定）

- 玩家可见：利姆露 6 个主动技能与徐凤年 5 个主动技能的说明卡现在都会显示对应的伤害公式，利姆露技能说明卡里的目标、消耗与冷却分行排布，不再重复显示消耗。
- **参照其它西游角色说明卡写法**：对照狂刀（`6021`/`6022`/`6039`）、苍龙破晓（`10092`/`10093`/`10095`）、天海麒麟星（`10098`/`10099`）与流萤（`10622`）经 `XHelpCard` 渲染后的 `伤害：` 行口径，统一采用 `\c[1]伤害:[每段](固定底数+己·魔攻/物攻*系数)*(1+技能等级)[*(1+捕食层数*N%)]`（多段招标明「每段」，单段招「剑三·三斤」省略「每段」），在 `XHelpCard`／`XSkinCard` 下自动归入「伤害怎么算」分节。
- **利姆露 6 招（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/rimuru.gd`）**：
  - 新增 `XRimuru._damage_line(id)`，底数取 `SK_BASE[id]`、系数取 `skill_coef(id)`（随 `XMagicWeapon.SCALE_99_TO_888` 动态切换：`19614` 暴食之王·别西卜 `66000`↔`145000`，`19615` 吞噬吧，黑炎！ `14500`↔`25000`），`19613` 神之怒与 `19614` 暴食之王·别西卜按 `STACK_BONUS_PCT[id]` 动态拼入 `*(1+捕食层数*20%)`／`*(1+捕食层数*25%)`，与 `XRimuru.formula()` 实算完全一致。
  - 9952 水刃、19611 黑雷、19612 黑炎狱、19613 神之怒、19614 暴食之王·别西卜、19615 吞噬吧，黑炎！全部拆开原「｜」拼行；有 MP/TP 消耗的 4 招由 `XHelpCard.desc_params` 自动输出消耗，删去手写重复消耗行；0 消耗的 2 招（9952、19615）单独保留一行 `消耗：无`；多条效果行按 `_extra_row` 倒序插入规律调整使主效果排在首条。
  - 实际伤害逻辑（`formula()`、`damage_ops()`、`_make_damage()`、数值常量）零改动。
- **徐凤年 5 主动（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xufeng.gd`）**：
  - 新增 `XXufeng._atk_damage_text(atk_mul, multi_hit)`，底数取 `GUNLONG_BASE`（666666），系数分别取 `sword_atk_mul(id)`、`jian9_atk_mul()`、`gunlong_atk_mul()`，随 `XMagicWeapon.SCALE_99_TO_888` 动态切换（`9987` 剑一·龙蛇 `69000`↔`110000`、`9988` 剑二·并蒂莲 `184000`↔`296000`、`9989` 剑三·三斤 `368000`↔`592000`、`9995` 剑九·六千里 `384000`↔`580000`、`9998` 剑气滚龙壁·封印 `92000`↔`139000`），与 `_set_atk_formula()`／`_patch_9998()` 实算完全一致。
  - 剑四～剑八（9990～9994）维持被动不写伤害行，实际伤害逻辑与数值常量零改动，天启篇与共享原表零改动。
- **专项测试与断言更新**：
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xufeng_t586.gd`：`CARD_BANNED` 移除原禁写公式系数数字（保留对外措辞与代码变量禁词），新增 5 个主动技能必含动态伤害公式及 `SCALE_99_TO_888` 双档联动断言。
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xufeng_rework.gd`：更新剑一～剑三主动与 9998 剑气滚龙壁·封印的伤害行断言为必含动态公式，并验证 9998 在 `SCALE_99_TO_888 = false` 下随动切换。
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_rimuru_rework.gd`：新增 `_check_rimuru_skill_cards()`，校验 6 招在 `SCALE_99_TO_888` 双档下的动态公式、19613/19614 捕食加成段、无「｜」拼行、消耗行零重复与对外文字守卫。
- **验证**：
  - 本机专项（`--headless --audio-driver Dummy`、临时 `HOME`、`XIYOU_TEST_MODE=0`）：
    - `tests/xiyou_xufeng_t586.tscn`（`T586_BENCH=0`）：69/69 通过
    - `tests/xiyou_xufeng_t585.tscn`：29/29 通过
    - `tests/xiyou_rimuru_rework.tscn -- --no-bench`：124/124 通过
    - `tests/xiyou_xufeng_rework.tscn`：66/66 通过（含 D272 五回合木桩全档）
    - `tests/xiyou_tianqi_xufeng.tscn`：31/31 通过
  - `发行空壳.py check`：通过（退出码 0，102 个脚本，1087 个函数都有）
  - 云端选测（提交 `778e983a25`，分支 `ci/luiluu/t767`，基准 `49fbf0e0dc9501c7562a5b5d50a50791b4771ff8`）：32 个场景、3 片全部通过（最长一片 9.9 分钟），运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48233713964
- **前后对比截图（均已入仓）**：
  - 利姆露 6 招改前：`00_项目管理/交付截图/luiluu_t767/01_rimuru_before.png`
  - 利姆露 6 招改后：`00_项目管理/交付截图/luiluu_t767/02_rimuru_after.png`
  - 徐凤年 5 主动改前：`00_项目管理/交付截图/luiluu_t767/03_xufeng_before.png`
  - 徐凤年 5 主动改后：`00_项目管理/交付截图/luiluu_t767/04_xufeng_after.png`

## 交接板

- 下一步：合并 `luiluu/t767` 后即可关闭 T767。
- 用户试玩说明：利姆露 6 个主动技能与徐凤年 5 个主动技能的说明卡已补全伤害公式；利姆露技能说明卡已拆行且消耗不再重复显示，实际伤害不变。
- 需要用户决定：无

## 进度账

- 西游角色说明卡收口（利姆露／徐凤年）：100%，利姆露 6 招与徐凤年 5 主动说明卡均已补齐动态伤害公式并通过本机专项、发行空壳检查与云端 32 场景选测。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XRimuru._damage_line`（新增内部函数） | 6 处内部调用（`git grep -nE '[^[:alnum:]_]_damage_line[[:space:]]*\(' -- '*.gd'`，不含定义共 6 处：`rimuru.gd:1390,1430,1452,1475,1499,1523`） | 仅由 `XRimuru._patch_water_blade_9952` 与 `XRimuru._build_out_skill` 组装 6 个专属主动技能说明卡伤害行，读取 `SK_BASE`/`skill_coef`/`STACK_BONUS_PCT`，不改任何计算逻辑。 |
| `XRimuru._patch_water_blade_9952` | 1 处内部调用（`git grep -nE '[^[:alnum:]_]_patch_water_blade_9952[[:space:]]*\(' -- '*.gd'`，不含定义共 1 处：`rimuru.gd:1291`） | 仅由 `XRimuru.rec` 在西游档副本分派 9952 水刃时调用；仅改 `note`/`meta` 说明行，不动 `s.damage` 及任何战斗结算。 |
| `XRimuru._build_out_skill` | 1 处内部调用（`git grep -nE '[^[:alnum:]_]_build_out_skill[[:space:]]*\(' -- '*.gd'`，不含定义共 1 处：`rimuru.gd:1271`） | 仅由 `XRimuru.out_rec` 构建表外技能 19611～19615 副本时调用（缓存键含 `SCALE_99_TO_888`）；仅改 `note`/`meta` 说明行，不动 `s.damage` 及任何战斗结算。 |
| `XXufeng._atk_damage_text`（新增内部函数） | 10 处调用（`git grep -nE '[^[:alnum:]_]_atk_damage_text[[:space:]]*\(' -- '*.gd'`，不含定义共 10 处：`xufeng.gd:897,927,1030` 内部 3 处，`tests/xiyou_xufeng_rework.gd:154,207,212` 与 `tests/xiyou_xufeng_t586.gd:131,151,155,171` 测试 7 处） | 仅拼装徐凤年 5 个主动技能说明卡的伤害公式字符串，动态读取 `GUNLONG_BASE` 与传入的 `atk_mul`，不改实际公式或数值。 |
| `XXufeng._patch_active_sword` | 1 处内部调用（`git grep -nE '[^[:alnum:]_]_patch_active_sword[[:space:]]*\(' -- '*.gd'`，不含定义共 1 处：`xufeng.gd:225`） | 仅由 `XXufeng.rec` 在 `JIAN9=true` 时为 9987～9989 生成西游档副本时调用；仅新增一条 `伤害:` APs 行，不动 `damage` 字段、被动加成或 `JIAN9=false` 分支。 |
| `XXufeng._patch_jian9` | 1 处内部调用（`git grep -nE '[^[:alnum:]_]_patch_jian9[[:space:]]*\(' -- '*.gd'`，不含定义共 1 处：`xufeng.gd:229`） | 仅由 `XXufeng.rec` 在 `JIAN9=true` 时为 9995 生成西游档副本时调用；仅新增一条 `伤害:` APs 行，不动 `damage`、行动序列、收剑／力竭与冷却逻辑。 |
| `XXufeng._patch_9998` | 1 处内部调用（`git grep -nE '[^[:alnum:]_]_patch_9998[[:space:]]*\(' -- '*.gd'`，不含定义共 1 处：`xufeng.gd:241`） | 仅由 `XXufeng.rec` 为 9998 生成西游档副本时调用；仅将 `note`/`meta` 里的原文字替换为动态伤害公式，不动 `damage.formula`/`formulaGd`/`formulaProgram`。 |

## 本分支提交

- `778e983a2` T767：利姆露 6 招与徐凤年 5 主动说明卡补动态伤害公式、利姆露拆行去重消耗并更新专项断言（含前后对比截图）
