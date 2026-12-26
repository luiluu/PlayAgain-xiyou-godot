# 交付：luiluu/t938

- 车道／工作者：T938 启封装备卡逐句对代码／小A（gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·未经审查】T938 启封装备卡逐句对代码、98 套模板套实读、状态与错字清理及 64 招短定稿（dev.待定）
- 玩家可见：启封装备卡补齐全队元素光环与武具被动真实数值，98 套原版模板套改按启封真实档位与数值展示并清掉 15 件漏配套装的假档位，状态护盾/叠层毒/被动/持续整场战斗全部从数据实读，剔除符石武器 6 件失效「+200%」与不生效旧词条，破限之心隐藏原版高倍率行，修正 37 组装备背景错字，并落地 64 个主动技能的 ≤2 行精简简介。
- 第一段完成（提交 `ce713eda6`）：
  1. **P2-9**：`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_gear_card.gd` 的 `_collect()` 放行装备带来技能上的 `passiveELUP`，`A:4098`、`W:1111`、`A:1832`、`A:2675` 实读上卡。
  2. **P2-10**：`_collect()` 技能支补读 `passiveWPNM`/`passiveARMM`，`stat_rows()` 合并输出 `武具` 行，`A:136`、`A:341`、`A:4371` 实读正确数值并清旧数；`03_再刷重制_Godot/03_转换工具/装备卡反查.py` 补齐 `skill_rework.json["skills"]`、`CommonEvents.json` code 111、`weak_affix_table.json`、`general_books.json` 与 `.gd` 数组/字典/内联常量通道，第三类清零。
  3. **P2-11**：`03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/skin/skin_gear_detail.gd` 的 `set_data()` 缓存键补 `actor_key` 与 `env_key`。
  4. **P3-5～P3-8**：清重复旧数附加行（含 `A:4108`、`A:4130` 状态实读）、修 `A:4541`/`A:1907` 文案、`RACES` 补 `11 机械 / 12 外界`、`skin_card.gd` 启封副标题最小字号放宽到 `maxi(12, XUiSkin.FS_AUX - 3)`（西游档不变）。
- 第二段完成（本批落地）：
  1. **98 套模板套与假套装（第 5 项）**：`tianqi_gear_card.gd` 的 `suit_rows()` 与 `_template_suit_tiers()` 直接按 `XTianqiSuits.template_value()` 实读 98 套模板套（86 套单类 + 12 套 `tiers` 混合套，含 `abyss_gear` 改号的 `Suit 189 教爷`），`members()` 改走 `XDB.rec()` 读取启封视图；`suit_ids(obj)` 为空时返回空（清掉 `A:4027..4045` 共 15 件漏配 `<Equip Suit>` 的假套装档）。
  2. **状态实读与文案规范（第 4/5 项）**：`state_effect()` 与 `push_rows()` 新增护盾 `value_query`（`ST 612/614/641`）、叠层毒 `poison_tick` AST（`ST 460/488/498/505/506/703/831`）、`<DoT Formula>` 优先实读（`ST 834/933/54`）、`<SkillCertainHitss>`（`ST 605`）与 `base_desc != ""` 时合并状态备注被动（`ST 637/226/517`）；`removeAtBattleEnd` 永久状态标「整场战斗」（含 `W:1694` `ST 125 佛陀真身`）；`ST 481` 替换禁用词「掉血」→「损失生命」；跳过空状态（如 `ST 830`）与纯数字状态名 `"111"`。
  3. **已查实生效补齐与封顶修正**：修复 `_cap_field()` 中 `SkETypeHarmRi`（`wt:`）归入 `skill_pct` 12% 封顶（与 `XTianqiLedger._hit_share` 一致）；`stat_row()` 补 `s3` 药效（`A:271/497/921`）；`COND_RX` 补 `本场每` 保住 `A:8011/8012`「一穿四」；修 `_fixed_says()` 去重（`A:1584/1558/637/1611`）；`A:132` 专属行空格、`A:1179/4974/W:1640` 真实抵抗行露出。
  4. **不生效项与待修数据项清理（第 4/6 项，不动数据）**：符石武器 6 件（`W:1159..1163, W:1171`）去掉「+200%」；法宝隐藏原版旧成长行、星神护符隐藏原版随机浮动说明、无读取器标签（`BuffTime*`/`ImmunityBuff*`/`learningSkill*`）与已 `drop_if`/`effects_remove` 剥离及零代码项全部从卡面剔除进第二类清单，卡面全部由数据动态计算（待 T941 修数据后自动跟着变）。
  5. **破限之心启封分支（第 7 项）**：`garou.gd` 的 `relic_help_lines()` 加 `XTianqi.active(XState.current)` 分支，启封仅保留专属/形态/等级/进阶继承，不拼原版高倍率与旧成长（西游档保持原版 10 行零差异）。
  6. **37 组背景错字与 64 招超两行短定稿（第 8 项）**：`tianqi_gear_card.gd` `TYPO` 补齐 37 组背景错字；`skill_categories.json` 写入 64 招短定稿并重导 `全技能面板导出.tsv`（0 违规、64/64 电脑版卡宽 ≤2 行）。
  7. **反查与专项收口**：`装备卡反查.py`、`装备卡核数.py`、`装备卡反查_人工判定.json` 同步升级，重导 `04_验证/T907_反查/`，**第三类（漏写）0 条、待查实 0 条**；`tests/xiyou_tianqi_gear_card.gd` 补齐每条新规则撤掉会红的专项断言与西游档零差异核验。

## 实跑验证

- `t907_gear_dump.tscn` ＋ `03_再刷重制_Godot/03_转换工具/装备卡核数.py`（含 `装备卡反查.py`）：**`GEAR CARD CHECK PASSED`**（核对 3,429 件，能力 6,414 项，普攻 17 条，套装 444 件；反查 ①卡上有 32,690 条，②代码里没有 1,051 条，③漏写 **0** 条，待查实 **0** 条）。
- `xiyou_tianqi_gear_card.tscn`：**104/104 通过**（含第二段全部新增规则与西游档卡面零差异核验，0 SCRIPT ERROR）。
- `xiyou_tianqi_skill_category.tscn`：**68/68 通过**（0 SCRIPT ERROR）。
- `xiyou_character_gear_help.tscn`：**89/89 通过**（0 SCRIPT ERROR，西游档破限之心原版 10 行零差异）。
- `python3 03_再刷重制_Godot/03_转换工具/导出技能面板.py --check`：**`PANEL CHECK PASSED`**（1,346 招，0 处违规）。
- `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：**全部通过**（`全技能面板导出.tsv` 0 违规）。
- `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：**通过**（0 错）。
- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：**通过**（1,731 个 `.gd`，0 问题）。
- `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：25/26 项通过（唯一失败项 `量数公共脚手架` 因 sparse checkout 不含 `00_项目管理/归档/交付截图/luiluu_t692/量数/run.sh`，与本分支改动无关）。
- 推前安全扫描（密钥、兑换码明文、金融/经济源码、内部路径）：`SAFE_SCAN_OK`。
- 云端选测：没跑云端，**留给合批**（按公共规矩 v1.13，本分支建于 `luiluu/t907` 之上，相对 `main` 改动超百个文件，选测超 60 场，整套留给合批统一跑）。

## 交接板

- 下一步：由 cc 换家核查；`1226a`（含 `luiluu/t907`）入 `main` 后由协调通知合 `main` 或随合批并入；第 6 项数据问题移交 T941 处理。
- 用户试玩说明：启封装备卡 98 套原版套装、各类护盾/叠层毒/常驻状态、药效、冠军戒指、符石武器与破限之心均已按实际生效数据精确展示，修正 37 组背景错字，64 个技能简介精简至两行以内。
- 需要用户决定：第 6 项数据错清单已移交 T941，本单不动数据；另核实 `A:4537 禁锢之皇冕`（`etype=17` 神武栏）在 `rewards.json` 仍有引用、`W:2001 晨昏五蕴劫` 由 `Enemy 920`（`Troop 793`）掉落，均附下文备查。

## 进度账

- T938 启封装备卡逐句对代码：0% → 100%（第一段 1～3 项与第二段 4～8 项全部落地，反查漏写 0、待查实 0，64 招短定稿与专项全绿）。

## 可优化（流程／工具／效率）

- 已做：`装备卡反查.py` 补齐 `skill_rework`、`CommonEvents` code 111、`weak_affix_table`、`general_books`、`.gd` 常量、空状态识别与技能 `passiveELUP`/`passiveWPNM` 校验；`tianqi_gear_card.gd` 修 `SkETypeHarmRi` 封顶桶与 `members()` 启封视图同步（均可按本分支提交回退）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XGarou.relic_help_lines` | 6 处（`git grep -nE '[^[:alnum:]_]relic_help_lines[[:space:]]*\(' -- '*.gd'`） | 调用方 6 处逐处结论：`help_card.gd` 1 处（装备说明卡入口）、`garou.gd` 定义 1 处、`xiyou_character_gear_help.gd` 与 `xiyou_tianqi_gear_card.gd` 测试 4 处。新增分支严格以 `XTianqi.active(XState.current)` 守卫，西游档 89/89 全通过、原版 10 行零变化，启封档隐藏失效高倍率。 |
| `XTianqiGearCard.suit_rows` / `members` / `state_effect` / `push_rows` / `stat_rows` / `stat_row` / `capped` / `fix_typo` | `suit_rows` 3 处、`state_effect` 3 处、`push_rows` 7 处、`stat_rows` 6 处、`stat_row` 2 处、`capped` 5 处、`fix_typo` 2 处、`members` 658 处含他类同名方法（`XTianqiGearCard.members` 仅本模块与专项共 4 处，命令 `git grep -nE '[^[:alnum:]_](suit_rows\|state_effect\|push_rows\|stat_rows\|stat_row\|capped\|fix_typo)[[:space:]]*\(' -- '*.gd'`） | 调用方全部位于 `tianqi_gear_card.gd` 内部、`t907_gear_dump.gd` 及 `xiyou_tianqi_gear_card.gd` 专项，且均受 `XTianqiGearCard.on()`（即 `ENABLED and XTianqi.active`）守卫；西游档不进入该链路，零影响。 |
| `XSkinGearDetail.set_data` | 见第一段改动（`modes/xiyou/ui/skin/skin_gear_detail.gd`） | 仅增补缓存键维度（`actor_key`/`env_key`），防止换装/换人/切换西游-启封命中旧卡缓存，不影响参数签名与西游档逻辑。 |
| `XSkinCard` 副标题最小字号 | 见第一段改动（`modes/xiyou/ui/skin/skin_card.gd`） | 以 `XTianqiGearCard.on()` 守卫，西游档行为零变化。 |

## 本分支提交

- `ce713eda6` T938 第一段：修 T907 遗留 P2×3 与 P3×4，反查补齐通道第三类清零
- `e1d20fbc8` WIP: T938 第二段全库查实与 WIP 交接单
- （见当前 HEAD）T938 第二段：98 套模板套/状态/无效项实读清理、破限之心启封分支、37 组错字与 64 招短定稿

---

# 附：第 6 项数据错清单（移交 T941，本单不动数据）与第 7 项核查结论

## 一、第 6 项：写了而实战不生效／疑似数据写错清单（移交 T941）

| 装备（编号与名称） | 原意 | 为什么没生效（根因） | 补上要改哪 | 补上会变强多少 |
| --- | --- | --- | --- | --- |
| 7 件装备写 `passiveSPBST`／`passiveXPBST`：`A:133 麒麟啸风甲`、`A:134 御天麒麟`、`A:135 冥地麒麟`、`A:7989 麒麟啸风甲`、`A:3823 不惧`、`A:4514 止戈`、`A:3816 机钺` | 前 6 件：物/魔承伤 −10%（`A:4514` 另写 `<passiveIRUP:10>`，其掉率已由 `suit_single_fixed` 生效）；`A:3816`：每回合回生、回魔 +5% | `actor.gd` 只扫描技能备注里的 `passiveSPBST`/`passiveXPBST`/`passiveIRUP`，不读装备备注；`skill_rework.json["gear"]` 用 `note_add` 贴在了防具上 | `skill_rework.json["gear"]` 改用 `traits_set`（前 6 件 `code:23,dataId:6/7,value:0.9`；`A:3816` `code:22,dataId:7/8,value:0.05`） | 前 6 件物理与魔法承伤各降 10%（等效生存 +11.1%）；`A:3816` 每回合多回 5% 生命与 5% 魔法 |
| 8 件备注冒号后多空格：`A:3670 相唯`、`W:2021 星鹫赤羽`（停产）、原库 `A:3681`/`A:3778`/`A:3785`/`A:4369`/`A:4389`/`W:1539` | 提供固定百分比伤害或暴击伤害加成 | `actor.gd` `_note_scans` 正则不接受冒号后空格，整条标签被静默跳过 | `skill_rework.json["gear"]` 去掉冒号后空格（原库 6 件用 `note_sub`） | 受 `equip` 桶封顶：伤害至多 +8%～+10%、爆伤至多 +15%～+20% |
| 3 件重做法宝只写 `desc` 未接线：`A:3572 离火`、`A:3668 鸣贝`、`A:3673 含责` | 炎帝回 20% 魔 / 生命之水全体 5%→10% / 沙师弟受击 20% 反击怒击 | `skill_rework.json["gear"]` 只写了 `desc`，全仓无代码钩子 | 在对应技能或战斗钩子补装备判定 | 对应角色单件续航/群疗翻倍/受击反击强化 |
| 2 件重做法宝括号副效果未接线：`A:3560 紫啮`、`A:3600 启动` | 拳法/奥术交替、随机倍率下限提高 | 主增伤 `SkillPass` 已实装（+10% / +12% 封顶），括号副效无代码 | 如保留机制补战斗钩子，否则改短 `desc` | 视副机制系数而定（主增伤已实装） |
| 3 件停产专武 `W:1527`/`W:1544`/`W:1692` 银河钉锤 | 月痕（最大 TP +10/+20/+30） | `skill_rework.json["gear"]` `traits_remove` 删了原带 `passiveEXTTP` 的技能 3577/3578/3579 | 补回技能或移除 `desc`（均为停产专武） | 最大 TP 上限 +10/+20/+30 |
| `A:3741 超进化:墨锐` | 「坍缩黑洞」（`Skill 0939`）必中 | 原库误写 `<SkillCertainHit: 0936>`（`Skill 936` 是套装技能） | `skill_rework.json["gear"]` `note_sub` 改为 `0939` | 对应技能改为必中 |
| `W:1760 丧尸毒牙`（`ST 933 丧尸`） | `10000 + (幸运 + 物攻) × 125` 毒伤 | 原库 `<DoT Formula>` 拼成 `a.atkt` | `skill_rework.json["states"]["933"]` 修为 `a.atk` | 毒伤补回 `物攻 × 125` |
| `A:4242 究极进化:深窟水蛇`（`ST 831 紫毒IV`） | 每层每回合 `敏捷 × 80` 伤害 | `ST 831` `poison_tick` 实际 `value=20.0`（误抄紫毒 III） | 修 `ST 831` `poison_tick` 为 `80.0` | 单层毒伤 ×4（敏捷 ×20 → ×80） |
| `A:4336 邪光猪`（`ST 830 邪光领域`） | 概率附加愤怒/领域状态 | `ST 830` 为空状态（`restriction=0`，无 traits/effects） | 补状态效果或保持剔除 | 新增控制扰动，当前零影响 |
| 15 件漏配 `<Equip Suit>` 套装件：`A:4027..4029` 青龙啸月、`A:4031..4033` 白虎月胧、`A:4035..4037` 朱雀炽焰、`A:4039..4041` 玄武黑耀、`A:4043..4045` 厌世麒麟 | 3 件套效果 | 备注写了套装文字但漏配 `<Equip Suit>`，`suits=[]` | 如保留套装补 `<Equip Suit>` 并定模板 | 补回 3 件套完整增益 |
| `A:4088 阎罗兜帽` | 免疫状态 10 | 原库把 `<passiveSTREG00010>` 写在防具上，引擎只读技能 | 改为 Trait 14 | 补回状态 10 免疫 |

## 二、第 7 项：高数值装备与 `W:1503` 残毒核查结论

1. **`W:2001 晨昏五蕴劫`**：暴击/命中 +100%、魔攻 ×1.1（封顶 +10%）生效；元素增伤已在 `gear_elem_amp.json` 压至 30%，`passiveCrHarmRi`/`passiveHarmRi`/`SkillTypesDvup` 均过 `equip` 桶封顶（爆伤 20%、伤害 10%、技能 12%）；掉落配置关联 `Enemy 920`（`Troop 793`，公共事件可触发）。
2. **`A:7904..7911 破限之心`**：招募 173 饿狼（`CE 9009`）获得并随进阶升级；启封已剥离原版 33%～999% 增伤与 1888% 暴击，唯一生效特效为 `garou.gd:232` 战斗进化每层 +1%（满层 10 层共 +10%）；已加启封分支清干净原版高倍率行。
3. **`W:1503 传承：破杀` 残毒**：**真有**。`<Replace Attack: 2816>` 普攻替换为 `Skill 2816 破杀`，其 `effects` 挂 `State 474 残毒`（每回合 1,000 毒伤，2 回合），且自身另带 `PushState0016`（`State 16 碎甲V`，1 回合），两者均真生效。
4. **其余高数值条目**：`A:4963..4980 星神护符` 属 `etype=12` 已删栏位（`tianqi_slot_swap.gd` 全换道具，拿不到也穿不上）；`W:2025 天顶剑·极` 已停产移出；`A:4536 神魔战纹` 与 `A:4537 禁锢之皇冕` 属 `etype=17` 神武栏（所有倍率已过总账封顶，`A:4536` 原假增伤句已剔除）。
