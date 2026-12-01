# 交付：luiluu/t644

- 车道／工作者：T644 T628 K-D 改型（cc，claude-opus-5-5＋medium，P8）
- 依赖：从 `main` `0ae4dc7a0` 切；与 T641（K-A）、T642（K-B）、T643（K-C）同改 `skill_rework.json` 的 `tune` 段，本单只在 `tune` 末尾新加 `T644` 一层，不碰别的层。
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【cc·T644·未经审查】天启篇 K-D 改型：剑九可重复、释魂刀冷却、米拉准备 1 回合、拳一每拳 2（dev.待定）

- 依据：私密仓 `重制设定/天启篇_超强者系数口径_T628_v1.1.md`（`f2f03d12`）第二节、第六节第 3、4、5、7 件、第七节 K-D 行；Kyo 12-01 事项 125「全按推荐」。只管天启篇，西游档零改动（`XTianqiSkills.cards_on()` 守卫；专项 `xiyou_unchanged`）。不碰 `xufeng.gd`、`generated/db/Skills.json`。
- `skill_rework.json` 新覆盖层 `tune.T644`，叠在 D287 之后，开关 `XTianqiBase.TUNE_T644`（默认开；关掉＋`XTianqiSkills.reload_table()` 照 D287）。改了四招、一行角色：

| 招 | 改前（D287） | 改后（T644） | 纸面（含档，×2.5） |
| --- | --- | --- | --- |
| 9995 徐凤年 剑九 | 终式，冷却 99（每场一次），放完挂 10833 剑竭（下回合不能动），八段×物攻40% | 大招，冷却 6，不挂剑竭，八段×物攻75%，斩杀（目标生命＜30%）翻倍保留 | 15，满条件 30（大招上限） |
| 1 号普攻·徐凤年（`actors.152.attack1`） | 物攻×1（＋剑意追加 30%） | 物攻3＋生命上限1%（＋剑意 30%） | 8.125，含剑意约 10.6（常规 8～11） |
| 10218 甚尔 释魂刀 | 普攻，无冷却，一段 物攻2 | 爆发，冷却 3，两段，每段 物攻3＋生命上限1% | 16.25（爆发 16～20），单段 8.125 |
| 10151 米拉 黑日焚界 | 准备 2 回合（Warmup 2），三段×(物攻4＋魔攻1)，卡上写「准备 2 回合，伤害 +50%」 | 准备 1 回合（Warmup 1），四段×(物攻3＋魔攻1)，卡上去掉 +50% | 每个目标 40（准备 1 回合放宽后主目标上限 41） |
| 9934 拳一 普通一拳 | 随机两敌，每拳 物攻3＋生命上限1% | 随机两敌不动，每拳 物攻2 | 每拳 5，木桩两拳 10（常规） |

- 代码（都在天启篇守卫里）：
  - `core/tianqi_skills.gd`：叠层名单加 `T644`；新增 `attack1_spec(a)`，`attack1_formula` 先读角色行 `attack1`，没写的照 `ATTACK1_SPEC`（只在 `attack1_applies`＝`cards_on` 之后走）。
  - `core/toji.gd`：新增 `shihun_hits()`，天启篇且 `TUNE_T644` 开着时释魂刀 2 段，否则照原版 1 段（`_tq()`＝`cards_on()` 守卫）。
  - `core/tianqi_base.gd`：开关 `TUNE_T644`。
  - `03_转换工具/天启篇数据校验.py`（`TUNE_KEYS`）、`天启篇漏项扫描.py`（`TUNE_ORDER`）加 `T644`，同游戏叠法。数据校验退出码 0。
- 专项：新增 `tests/xiyou_tianqi_t644.tscn` 27/27（四招规格与实打、徐凤年普攻正式＝预估、别人普攻照 ×1、回退、西游档）；`xiyou_tianqi_xufeng` 剑九段按开关分两态（开：八段、不挂剑竭、能动、冷却 6）；`xiyou_tianqi_phase4` 看 D189～D198 各层时连 T644 一起关；`xiyou_tianqi_t528` 释魂刀断言按开关分两态。
- 玩家可见：天启篇徐凤年剑九每 6 回合能再放、放完能接着行动；甚尔释魂刀改成两段、冷却 3 回合；米拉黑日焚界开战等 1 回合就能放；拳一普通一拳伤害降低。

## 卡面文字（待小A 文字审）

以下是本单写的玩家可见文字（技能说明框里 `\c[1]` 那几行和改了的表头），都是草稿：

- 9995 剑九：「效果：八段；目标生命低于30%时伤害翻倍」「伤害：每段 物理攻击×75%（斩杀时每段×150%）」「冷却：6回合」（删掉「放完自己1回合不能动」「每场战斗只能用一次」）
- 10218 释魂刀：「效果：两段；无视物防30%」「伤害：每段 物理攻击×3＋生命上限×1%」「冷却：3回合」；原表头「攻击次数：1」改「攻击次数：2」
- 10151 黑日焚界：「效果：黑龙形态；准备1回合；四段」「伤害：每个敌人每段 物理攻击×3＋魔法攻击×1」；原表头「准备时间：2回合」改「准备时间：1回合」、「攻击次数：1」改「攻击次数：4」
- 9934 普通一拳：「效果：随机两个敌人各一拳；回复20点TP」「伤害：每拳 物理攻击×2」
- 徐凤年普攻：1 号技能卡面共用，没改字（原版「攻击」卡不写系数）。

## 交接板

- 下一步：K-C（T643）量数时按这一层的纸面数标定；K-B（T642）合并后黑日焚界副目标按 ≤21 分算（本层全体每个目标都吃 40，比 D287 的 37.5 多一点，K-B 前副目标暂时超副目标上限）。
- 需要用户决定：
  1. **10164 终焉王权变空**：卡上效果是「黑日焚界准备回合减至1回合」，现在底子就是 1 回合，这个被动没用了（`mira.gd` `tq_battle_start` 里的取小照留，没影响）。要不要给它换个效果，或改成「准备回合减至0」？本单没动。
  2. **甚尔自动战斗**：释魂刀是甚尔第三形态的攻击指令。手动时冷却中「攻击」灰显，要切咒具或防御；**没开智能 AI 的自动战斗**按原版直接选攻击指令、角色行动不查冷却（`battle_logic.gd` 行动无效判断只对敌人），所以冷却中仍会放释魂刀。开了智能 AI 照可用性选，没问题。要不要在天启篇自动战斗里补一条「攻击指令冷却中就换成别的」？本单没动（超出只改表和守卫代码的范围）。

## 进度账

- 无（数值口径接线，量数在 K-C T643）

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiSkills.attack1_formula` | 1 处（`git grep -n 'attack1_formula' -- '*.gd'`，`core/formula_execution.gd:44`） | 调用方 1 处逐处结论：只在 `attack1_applies`（我方、1 号技能记录、`cards_on`）为真时调；没写 `attack1` 的角色规格仍是 `ATTACK1_SPEC`，结果逐位不变（专项 `others_attack1_x1`、`xiyou_tianqi_attack1` 全过） |
| `XToji` `start_action` 里释魂刀段数 | 1 处（`toji.gd` 自己，`action.count`） | 调用方 1 处逐处结论：西游档 `_tq()` 假，`shihun_hits()` 返回 1，同原版；`xiyou_toji`、`xiyou_toji_battle` 全过 |
| `XTianqiBase.TUNE_T644` | 新开关，读处 3 个（`tianqi_skills.gd` 叠层、`toji.gd` `shihun_hits`、测试） | 新加的，默认开 |
| `XTianqiSkills.data()` 叠层名单 | 1 处 | 多叠一层 `T644`，键只有 9995、10151、10218、9934、actors.152 |

## 验证

- 本机专项（`07_开发环境/并行测试.py`，`--headless --audio-driver Dummy`）：`xiyou_tianqi_t644` 27/27；另 21 个全过：`xiyou_tianqi_xufeng`、`xiyou_tianqi_skills`、`xiyou_tianqi_phase4`、`xiyou_tianqi_t528`、`xiyou_toji`、`xiyou_toji_battle`、`xiyou_mira_battle`、`xiyou_tianqi_attack1`、`xiyou_xufeng_t586`、`xiyou_xufeng_t585`、`xiyou_xufeng_rework`、`xiyou_tianqi_smart_ai`、`xiyou_tianqi_balance`、`xiyou_garou_battle`、`xiyou_tianqi_trumpet`、`xiyou_tianqi_suit_template`、`xiyou_qiyu`、`xiyou_battle_stream`、`xiyou_gojo`、`xiyou_tianqi_shell_hide`、`xiyou_json_cache`（phase4、t528 第一轮挂，是它们关 D287 看下层时 T644 还开着，跟改后重跑过）。
- `03_转换工具/天启篇数据校验.py` 0；`测试天启篇数据校验.py` 179 OK；`测试天启篇漏项扫描.py` OK；`07_开发环境/语法检查.py` 通过；`07_开发环境/工具回归.py` 全过；`07_开发环境/发行空壳.py check` 0。
- 云端选测：通过，提交 `9801927c9`（ci/luiluu/t644），基准 main `0ae4dc7a0`，117 个场景、16 片，`gh run watch` 前台等完 success：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46674776445
- 没量数（量数口径：本卡不量数，量数在 K-C T643）。

## 本分支提交

- `280154796` WIP: T644 K-D 改型（tune.T644）
- `9801927c9` T644 专项跟改：phase4、t528
- 交付单提交（本条之后）
