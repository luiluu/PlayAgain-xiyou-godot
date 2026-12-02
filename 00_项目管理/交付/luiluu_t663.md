# 交付：luiluu/t663

- 车道／工作者：小A（Neon＋high，职级 P8）· T663 天启卡面遗留（黄泉 10183 赤雨暴烈收口＋镜流 10194 星魂／黄泉段数／4578-4579 旧行／2628-2629／10196）
- 状态：可合并
- 公共规矩 v1.8＋附则 A
- 基线：`main` `1b06c12e5`（`github/main`，dev.1005，已含 T543）

## 变更记录草稿

## 2026-12-02 【小A·T663·未经审查】天启篇收口黄泉 10183 卡面与镜流／黄泉其余卡面遗留（dev.待定）

- 玩家可见：天启篇中黄泉（路痴刀客）「赤雨暴烈」卡面改为与实效一致的收口说明、「赤雨双缨」清除原版旧行；镜流（眼罩师祖）「命途：毁灭」星魂动态行仅列出天启篇仍生效的基础属性星魂、「月魄剑匣」清除原版旧行、「霜痕」「月隙」状态说明补齐镜流技能对其伤害 +10%、「血契」说明修正为「共 +15%」；原版西游存档零改动（玩家可见文字待 cc 审，D276）。
- 逐项改动（仅改天启篇，西游档零改动）：
  1. **黄泉 `10183` 赤雨暴烈（协调定 B）**：回码核实原版 `modes/xiyou/core/yomi_jingliu.gd:256-257` 的 `criticalAdd +6.66` 已被 `MODULE_CAP_ALL` 收口且未接 `tq_ops`／`note_add`，而 T643（dev.1003）是在该状态下调平黄泉（第 18 名）三招系数落表的。经请示协调定 B：不动代码数值，仅在 `modes/xiyou/tianqi_data/skill_rework.json` 将 `10183` `desc` 改为「效果：原暴击伤害加成已移除」（与 T543 对 `10179`／`10182` 的写法一致），保住 T643 刚落的 13 人名次。**备注：如果以后想补回爆伤，要和黄泉系数一起重新量。**
  2. **镜流 `10194` 命途：毁灭星魂动态行**：在 `modes/xiyou/core/yomi_jingliu.gd` 新增 `TQ_STAR_ROWS` 与 `star_rows()`（`_tq() and XTianqiSkills.MODULE_CAP` 开启时仅保留 `param_base` 仍生效的星魂 I／IV／V，滤掉已被 `MODULE_CAP` 收口的星魂 II 寒冰／III 普通战技／VI 强化战技；关 `MODULE_CAP` 或西游档照旧返回全部 6 条），`XYomiJingliu.help_rows` 与 `modes/xiyou/ui/character_help.gd` `_dyn2`（10194 `成长：已解锁星魂`）同步改读 `XYomiJingliu.star_rows()`。
  3. **黄泉 `10171`～`10174` 动态段数行**：`modes/xiyou/ui/character_help.gd:595-597` 按 `XTianqiSkills.cards_on()` 分流，天启篇改输出「（幸运达到物攻一半 +1段、等于物攻 +2段，多的每段算半段）」，不再硬编码 6666；西游档保持「（幸运每6666点＋1段，最多＋6）」。
  4. **专属法宝 `armor:4578` 赤雨双缨、`armor:4579` 月魄剑匣**：在 `modes/xiyou/tianqi_data/skill_rework.json` 补齐 `note_sub`，分别清除原版残留行「赤雨连势:战技命中带集真赤目标，该段伤害＋77%」与「所有寒冰伤害＋30%；本人主动技能伤害＋25%」。
  5. **霜痕 `2628`、月隙 `2629` 状态说明**：在 `modes/xiyou/tianqi_data/skill_rework.json` 的 `states` 段补齐 `{170}技能对其伤害 +10%`（对应 `yomi_jingliu.gd:175` `_j_tq_mult` `marks`，天启篇运行时展开为「眼罩师祖技能对其伤害 +10%」）。
  6. **血契 `10196` 文案**：在 `modes/xiyou/tianqi_data/skill_rework.json` 将「{170}剑技伤害一次 +15%」改为「{170}剑技伤害共 +15%」。
- 验证：
  - 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_t663.tscn`（`15/15` 通过，覆盖天启篇全部 5 条验收、`MODULE_CAP` 回退及西游档零改动）。
  - 本机单跑回归（均带 `--audio-driver Dummy` 与独立临时 `HOME`）：`xiyou_tianqi_t663` 15/15、`xiyou_jingliu` 104/104、`xiyou_jingliu2` 255/255、`xiyou_character_help_dyn` 255/255、`xiyou_yomi_battle` 142/142、`xiyou_actor_modules` 56/56。
  - 静态校验：`语法检查.py`（1321 个 `.gd`，0 问题）、`天启篇数据校验.py`（全部通过）、`发行空壳.py check`（98 个脚本，970 个函数都有）。
  - 云端选测：提交 `0b2f519d0b`（`ci/luiluu/t663`，基准 `1b06c12e58`），98 个场景、11 片全通过，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46821806568 。
- 未完成／已知问题：玩家可见文字改动（`skill_rework.json` 与 `character_help.gd:597`）待 cc 审（D276）。

## 交接板

- 下一步：送 cc 审本单玩家可见文字（D276）；通过后总装合并。
- 用户试玩说明：天启篇中黄泉（路痴刀客）赤雨暴烈／赤雨双缨与镜流（眼罩师祖）命途：毁灭／月魄剑匣／霜痕／月隙／血契的卡面和状态说明已与天启篇实效对齐；西游档无变化。
- 需要用户决定：无（10183 协调已定 B；若以后想补回爆伤，要和黄泉系数一起重新量）。

## 进度账

- T663 天启卡面遗留（10183／10194／6666 段数／4578-4579／2628-2629／10196）：0% → 100%，改动、专项测试与云端 98 场景选测全通过，待 cc 文字审后合并。

## 可优化（流程／工具／效率）

- 建议（归战斗／卡面核查车道）：本次顺查 `skill_rework.json` 时发现米拉状态 `2599`「龙心炽燃」卡面写「暴击伤害 +50%，不额外加基础属性」，而原版 `modes/xiyou/core/number_boost.gd:64` 的 `criticalAdd +9.99` 已被 `MODULE_CAP_ALL` 收口且 `XMira.tq_ops` 未接线（与本次 10183 同类），建议另开单核定改卡面或补接线（若补接需同步考量 T643 米拉名次）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XYomiJingliu.help_rows` | 7 处（`git grep -nE 'XYomiJingliu\.help_rows[[:space:]]*\(' -- '*.gd'`；全仓同名 `[^[:alnum:]_]help_rows[[:space:]]*\(` 共 34 处，其余 27 处为 `XToji`/`XBlackFlash`/`XTianqiGrowth`/`XSkinTemplatePage` 同名函数与定义，均不涉及） | 调用方 7 处逐处结论：`ui/help_card.gd:189`（技能说明卡渲染，天启篇改列仍生效的 3 条基础属性星魂，西游档保持 6 条）；`tests/xiyou_jingliu2.gd:280,285,287,288`（4 处西游档回归，零变化、255/255 通过）；`tests/xiyou_tianqi_t663.gd:72,160`（2 处新专项验证天启与西游双分支，15/15 通过） |
| `XYomiJingliu.star_rows`（新增） | 6 处调用＋1 处定义（`git grep -nE '[^[:alnum:]_]star_rows[[:space:]]*\(' -- '*.gd'`） | 调用方 6 处逐处结论：`core/yomi_jingliu.gd:454`（`help_rows` 内）；`ui/character_help.gd:601`（`_dyn2` 10194 已解锁星魂汇总行）；`tests/xiyou_tianqi_t663.gd:77,89,91,163`（4 处新专项验证天启 3 条、关 `MODULE_CAP` 回退 6 条、西游 6 条） |
| `XCharacterHelp._dyn2` | 5 处调用＋1 处定义（`git grep -nE '[^[:alnum:]_]_dyn2[[:space:]]*\(' -- '*.gd'`） | 调用方 5 处逐处结论：`ui/character_help.gd:658`（`_dyn2_view` 唯一正式调用方，天启篇 10171～10174 段数改按幸运／物攻比例、10194 星魂改读 `star_rows()`，西游档逐字不变）；`tests/xiyou_tianqi_t663.gd:75,98,161,167`（4 处新专项覆盖天启与西游双模式） |

## 本分支提交

- `0b2f519d0` T663：天启卡面遗留收口（10183 卡面／10194 星魂／黄泉段数／4578-4579 旧行／2628-2629／10196）
