# 交付：luiluu/t869

- 车道／工作者：T869 技能等级重做第一张（cc，claude-opus-5-6＋medium）
- 状态：进行中

## 变更记录草稿

## 2026-12-23 【cc·未经审查】T869 技能等级重做第一张：招式归并表、统一读等级入口、层数上限（默认关）（dev.待定）

- 依据：私密仓 `重制设定/启封_技能等级重做_v0.2.md` S1 与 6.2 的 8 处；D495～D498。只管启封，西游档不动。
- **总开关 `XTianqiSkillLevel.ENABLED` 默认关**，关着每一处都走原来那一行。上限降低会让 1～29 层伤害低 2%～12%，和低层调怪同一天打开。分开关 `CAP`（层数上限）、`GROUPS`（归并）。
- 归并表 `tianqi_data/skill_groups.json` 由 `03_转换工具/天启篇技能归并生成.py` 生成，能重跑、`--check` 查过期；人工只改 `天启篇技能归并_例外.json`。155 个角色、692 招（不含普攻），1012 个主动技能号个个有归属；给人看的全表和待过清单在 `04_验证/T869_技能归并/分类表.md`。
- 开着时：同一招的各个阶段共用一个等级和次数，换进阶、换形态不丢；追加招学在身上才共用，没学的照旧 0 级；本人所有替换普攻共用一个等级（甚尔、宿傩除外）。
- 上限按变量 20 查表 4～10 级，不读变量 8、13，不靠大厅对话，五个难度一样。练得比上限高的旧档按原等级，读档、升级、再存都不压。
- 存档只加一个键 `masteryGroups`（开着且用过才写）；旧的 `masteryLevels`、`masteryUses` 开着时不改，就是备份，关掉开关即还原。
- 读等级分成两个：练的 `XSkillMastery.effective`，实际的 `XSkillMastery.actual`（练的＋装备词条，词条恒 0，等 S3）。
- 玩家可见：无（默认关）

## 交接板

- 下一步：小A 高强度复核（甲档攒批），并过 `分类表.md` 第一到第七节；S2 剩下的见下。
- 用户试玩说明：无
- 需要用户决定：无

### 这张做到哪、没做什么

- 派单验收写了「上限随层数、旧档不压低」，所以 6.2 的 8 处（方案里归 S2）一起做了。**S2 还剩**：每级次数表（6／12 次）、到上限后存次数、新人从「上限 −3」起步、上限提升时大厅弹一次新提示。
- 11 级以上、13 级新效果、词条都没做。伤害函数仍夹在 10 级，S4 要改 `XTianqiSkills.mastery_damage`，每级 +10%（D500）。D500 同时取消了指定招，这张里本来就没留它的接口。内部结算的追加「只吃 10 级以上的部分」也留给 S4。
- 甚尔的普攻按方案保持各咒具各练各的；宿傩 10238 按方案读来源招 10229，自己攒的次数用不上（现状就这样）。

### 给小A 的清单（`分类表.md`）

- 第一节：名字不同的进阶。第三节：几招共用的追加，读几招里最高的等级（方案没写这种情况，我定的）。第七节：名字相近但没归在一起的，看有没有漏。
- 692 和方案的 641 差在口径：方案是按名字粗数的。这里把芙空、咩咩子（写在代码里）、功能招、独立的变招都算进来了，不开放的角色也在表里。没有逐招对过方案那份数。
- 我判的三处：诸葛孔明五行换系归一招；饿狼各阶主拳照现有继承表归一招；裴钱两套架势算两招。
- 治疗／功能／多段这几类靠类别和卡面文字自动分，没逐招看。

## 进度账

- 无

## 可优化（流程／工具／效率）

- 已做：归并与分类改成脚本＋例外表，招式改了重跑即可。
- 建议：把 `天启篇技能归并生成.py --check` 挂进 `检查.sh`，新加角色或新招忘了重跑会报（共用文件，归总装）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XSkillMastery.max_level` | modes 3 处、tests 22 处（`git grep -nE "XSkillMastery\.max_level\("`） | 加了可选参数 b，不给和原来一样。3 处：技能页只判是否大于 0；测试模式已给 b；斯盖只在上限开关关着时用 |
| `XSkillMastery.set_level` | modes 3 处、tests 38 处（同上换函数名） | 加了可选参数 keep，默认 false 同原来。饿狼进阶、斯盖觉醒传 true（只在层数上限开着时起作用），测试模式不传 |
| `XSkillMastery.level`、`uses` | modes 7＋2 处 | 开关关着多一次判断、结果同原来；开着读归并后的。异化无面读原主那一处按原主自己的归并读 |
| `XBattler.skillMasteryLevel`、`skillMasteryLevelOf` | modes 39 处（`git grep -nE '[^[:alnum:]_]skillMasteryLevel(Of)?\('`，含公式文字） | 改走 `actual`，词条恒 0，结果和 `effective` 相同，39 处不用改 |
| `MVEventCore._set_variables`、`mv_script` 的 `$.toaster` | 各处共用 | 只在开着、Map004 EV036、单独写变量 8 时跳过；提示只跳过「技能等级上限＝」开头的 |

共用文件：`core/toji.gd` 没有改（说明卡读的 `level()`、`uses()` 已经走新入口），和 T863 在这个文件上不冲突。T863 也改了 `skill_mastery.gd` 的 `damage` 和 `power.gd`，改的是别的行。

## 验证

- **停在这里（12-23，项目经理cc 叫停让测试位）**：代码、归并表、专项都提交了。下一步：跑第 2～4 批 24 个专项（`/tmp/t869_batches.sh` 的后三行；没了就照下面名单），再 `git merge main`、跑 `交付自检.py`、改状态、回报。
- 已过（本机，8 个场景全绿）：新专项 xiyou_tianqi_skill_level 54/54，xiyou_skill_mastery 306/306，xiyou_tianqi_skills 257/257，xiyou_tianqi_t850_old_skills 55/55，xiyou_cat 1033/1033，xiyou_toji 75/75，xiyou_test_mode 88/88，xiyou_save_corrupt 53/53。
- 关着和 main 一样：临时探针拿 main 的旧 `skill_mastery.gd` 和新的做同样的随机操作，启封档、西游档各 11 个角色，15400 步的等级、次数、上限、伤害、费用、冷却、存档逐项相同（探针没入库）。
- 语法检查、发行空壳 check、天启篇数据校验、漏项扫描 --strict、工具回归已过。
- 没跑：xiyou_garou_progress xiyou_garou_battle xiyou_raven_battle xiyou_raven_soul xiyou_t775_yomi_raven xiyou_sukuna_battle xiyou_toji_battle xiyou_power xiyou_save_slim xiyou_save_cold_load xiyou_tianqi_save xiyou_determinism xiyou_equipment_clone_state xiyou_tianqi_hall xiyou_common_scripts xiyou_skill_change_to xiyou_panels xiyou_skill_page xiyou_battle xiyou_tianqi_gem_power xiyou_caocao_tianhu_states xiyou_yunshang xiyou_formula_rest xiyou_dungeon
- 没跑云端：只跑了本机相关专项；`选测.py main --list` 几乎选中全部场景（动了 `battler.gd`、`xstate.gd`），留给总装合批时跑。

## 本分支提交

- 172cdbb32 归并表生成、运行时入口与 8 处上限改法
- 之后：专项、发行空壳特例、本交付单
