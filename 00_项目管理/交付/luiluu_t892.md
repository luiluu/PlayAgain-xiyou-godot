# 交付：luiluu/t892

- 车道／工作者：小A（gemini-4-neon-high，T892 启封游戏内文字优化及返修收尾）
- 状态：可合并

## 变更记录草稿

## 2026-12-24 【小A·未经审查】T892 启封游戏内文字优化与返修收口（dev.待定）

- 玩家可见：全面优化启封模式界面按钮、小标题、空态、技能／状态说明、装备词条、异化工坊、七印祭坛、商店、选项页、全灭画面与系统提示，去掉大白话、公文腔、冗余重复与内部黑话／精确掉率；副属性折算倍数直接乘入技能伤害行；精简短句的完整规则均收纳进「Y 详情」或「完整规则」展开，数字、条件与次数逐条不变；异化工坊按 D515 口径整屏重排（两字名目、无冒号、属性数字随 T888 上色、精魂千分位、异化核页展示收益与代价）；西游档文字零改动。
- 按复核报告全收 P2-1～P2-9、P3-1～P3-4：
  - P2-1（`core/tianqi_growth.gd:382`）：补回「高难」成长条件（「仅最高层往下 %d 层内、高难与终局副本获胜时成长」）。
  - P2-2（`tianqi_data/qiyin_equip.json`、`core/tianqi_qiyin_equip.gd`）：拆分 `fail_melt`（「熔炼失败」）与 `fail_exchange`（「兑换失败」）。
  - P2-3（`ui/skin/skin_battle_2c.gd:1349`）：全灭画面桌面端改回「确定 返回标题」（触屏端「轻触 返回标题」）。
  - P2-4（`ui/skin/skin_battle.gd:247,259`）：战斗资源余量改回「用后剩 ×%s／用后剩 %s」。
  - P2-5（`tianqi_data/secret_books.json`）：人物对白 `greeting` 恢复原句「人族的后来者，我们在与天道的对抗中失败了。以人道意志碎片换取传承功法与法宝吧。」。
  - P2-6（`ui/alien_workshop.gd`、`ui/skin/skin_alien_workshop.gd`、`core/alienation.gd`、`core/tianqi_alien_gear.gd`、`tianqi_data/alien_gear.json`）：异化工坊整屏重排，一项一行左两字名目右数值、精简按钮与空态、去掉与页签同名重复标题、异化核页展示收益与代价、接入 T888 `XStatText`/`XStatLabel` 属性标色、重铸与吸取精魂改为千分位显示；西游档全路径带 `XTianqi.active` 守卫不动。
  - P2-7（`tianqi_data/brand.json`、`qiyin_gear.json`、`xinmo_traits.json`、`trumpet.json`、`affix_text.json`、`core/tianqi_fukong.gd`、`core/tianqi_miemiezi.gd`）：补回涤尘、定形、溢出伤害、追斩、落星记页、透骨、逆流、首回合无消耗、引爆全场裂伤、自身首个伤害技能等处主语与条件。
  - P2-8（`core/boss_status.gd:200`）：首领状态面板无说明兜底补齐 `XTianqi.active(XState.current)` 守卫，西游档保留「此状态没有文字说明。」；全仓共用文件逐一复查守卫无遗漏。
  - P2-9（`tests/xiyou_tianqi_card_cast.gd:520`）：修复折扣正则末尾追加 `(?!\s*概率)`，不动卡面，`xiyou_tianqi_card_cast_2` 回到 3/3。
  - P3-1～P3-4：修好 `tests/t892_shots.gd` 补拍 1280×720 与手机横屏 2340×1080 共 26 张图（覆盖装备列表与 Y 展开完整规则、异化工坊四页＋图鉴、熔炼／兑换失败、七印祭坛、商店、选项页、全灭画面）；清理残余大白话／停用词（几率→概率、能量→TP、算了／再想想→取消／返回、现在不能→不可等，按 T888 统一物抗／魔抗／双抗）；`tests/t892_west_diff.gd` 升级为全表快照；`core/tianqi_affix_text.gd` 新增 `_rule_tail` 去除 Y 展开「完整规则」中与短行重复的前缀。
- 合入底座：已合并 `main`（`84b396a73`）与 `luiluu/t888`（`a97354c99`）；返修严格避让 T893，未动 `skill_rework.json`、`skin_card.gd`、`help_card.gd`、`tianqi_skill_category.gd`。

## 交接板

- 下一步：
  - 合批后按本单「跳过的行名单」补齐与 T871、T881～T886、T893 并发避让的残余文案。
  - 整套全量回归归合批统一跑。
- 用户试玩说明：启封全界面、异化工坊与说明文字已按 D514／D515 精炼并接通 T888 属性标色；异化核页展示收益与代价、精魂采用千分位；装备短句背后的完整规则可在「Y 详情」展开查看，西游档文字零改动。
- 需要用户决定：无

## 进度账

- 启封文字优化（T892）：0% → 100%（初稿＋复核返修 P2-1～P2-9、P3-1～P3-4 全收），依据：26 张 1280 与手机横屏实机截图逐张审阅通过、27 场专项测试全绿（含 `card_cast` 四份与 `card_cast_2` 3/3、`stat_text` 620/620）、西游全表 25,730 条说明卡＋2,803 状态＋7 角色状态页＋首领状态面板与 `84b396a73` 零差异对照通过、数据校验与发行空壳 0。

## 可优化（流程／工具／效率）

- 已做：维护 `03_再刷重制_Godot/01_Godot工程/tests/t892_west_diff.{gd,tscn}`（全表西游零差异快照）与 `tests/t892_shots.{gd,tscn}`（1280 与手机横屏 26 张实机截图工具，支持 `--only=ws`／`--only=equip` 局部补拍），均不改游戏逻辑，可随时删除回退。

## 自调文案逐句核对代码（相对复核改写表的 5 处＋顺手 1 处）

以下文案在复核表基础上结合 T888 新属性口径与代码逻辑自调，均已逐句核对战斗／界面实现确认意思与条件完全一致：

| # | 位置 | 改后文案 | 代码核证结论 |
| --- | --- | --- | --- |
| 1 | `modes/xiyou/core/guardian_rework.gd:113-114` | 6106「裂隙共鸣」／6056「灾厄淬炼」：「效果：最大生命与六项基础属性各 +1 层（每层 +12%，上限 3 层）；回复最大生命 12%」（原「攻防敏运六项」） | 核对 `Skills.json` 技能 6106／6056 的 `effects` 为 `code=31`（Add Buff），`dataId` 依次为 `0, 3, 5, 2, 4, 6, 7`，即最大生命与物攻、物抗、魔攻、魔抗、敏捷、幸运六项基础属性；去掉旧「防」字，意思完全准确。 |
| 2 | `modes/xiyou/core/tianqi_orb_sets.gd:78-79` | 曜岳套：`effect_tpl`「造成物理、大地或神圣伤害时，自身双抗与异常抗性 +%s%%，持续 2 回合」；`rule` 同步改「双抗」（原「物防、魔防」） | 核对 `modes/xiyou/core/tianqi_orb_sets.gd:943`：`if b is XActor and i in [3, 5] and st.yaoyue.has(b)`，确实同时按比例提升 `param 3`（物抗）与 `param 5`（魔抗），写「双抗」完全准确。 |
| 3 | `modes/xiyou/tianqi_data/rewards.json:47` | 混子之盾（碎）：「开场嘲讽 %d 回合（敌人只打你），双抗 +%d%%。代价：自身伤害 −%d%%。」（原「物防、魔防 +%d%%」「自己的伤害」） | 核对 `modes/xiyou/core/tianqi_rewards.gd:561-562`：`if not pp.is_empty() and (i == 3 or i == 5): mult += float(pp.def_pct) / 100.0`，确为物抗与魔抗同时加成，写「双抗」完全准确。 |
| 4 | `modes/xiyou/tianqi_data/qiyin_gear.json:514,803` | 判决（514 行）：「被攻击时反击 1 次「判决」：伤害＝自身最大生命 5%，不吃增伤、无视双抗」；`ignore_def_pct`（803 行）：「此击无视 33% 双抗」（复核表原写「防御」） | 核对 `modes/xiyou/core/tianqi_qiyin_effects.gd:570` 判决通过 `_lose_hp` 直接扣血，同时无视物抗与魔抗；`tianqi_qiyin_effects.gd:1030-1034` `ignore_def_pct` 同时乘算 `physicalDefenseRate` 与 `magicalDefenseRate`，确为无视双抗。 |
| 5 | `modes/xiyou/ui/alien_workshop.gd:745` | `swallow` 配置说明：「借用所选武器特性，武器占用中，战斗中衣物栏失效。解除配置即归还。」（复核表原笔误写「借用所选衣物特性，衣物占用中，战斗中不可换衣」） | 核对 `modes/xiyou/ui/alien_workshop.gd:655` `_donor_options` 限定供体为 `kind == "weapon"`（武器），且 `modes/xiyou/core/alien_battle.gd:1976-1982` 战斗中借用供体武器特性并清空禁用 `etypeId == 4`（衣物栏）、解除配置后释放供体；改后与代码完全一致。 |
| 附 | `modes/xiyou/core/tianqi_fukong.gd:601` | 咩咩子 50 级「裂地冲撞」：「效果：物抗 −20%（2回合）…」（原「物防−20%」） | 核对 `modes/xiyou/core/tianqi_miemiezi.gd:381-389,877` 所加 `ST_ARMOR_BREAK`（11526）仅 `TRAIT_PARAM dataId: 3`（物抗），单写「物抗」完全准确。 |

## 短句 → 规则放在哪

| 界面／数据短句 | 原完整规则（数字、条件、次数不变） | 规则放在哪（展开入口） |
| --- | --- | --- |
| 词条短行：`伤害 +{v}%`（`final_damage`、`first_strike`、`last_stand`、`headhunter`） | 与先声、背水、猎首等同类伤害加成在同一相加池累加，不另乘；先声／背水／猎首触发条件完整保留 | `XTianqiAffixText.detail_rule_rows`（经 `_rule_tail` 去重前缀）→ 接入 `XSkinItemPage.card_data` 的 `detail_sections`（Y 详情展开，覆盖物品／装备右牌／商店／仓库）与 `XSkinGearDetail` tab 0「── 完整规则 ──」 |
| 词条短行：`{who}·{skill} 等级 +{v}`（`skill_level`） | 仅 `{who}` 的此技能生效，最高 13 级；未习得暂不生效，他人穿戴无效 | 同上 |
| 词条短行：再释放／连击／再动（`recast`、`combo`、`reaction`） | 免费再放一次（含段数）、普攻及按攻次结算技能生效、额外行动不再触发再动、品质／品阶限制 | 同上 |
| 七印武器「一发入魂」：`耗尽魔法，每 10% 伤害 +5%` | 消耗全部剩余魔法，按最大魔法每 10% 计，伤害 +5% | `XTianqiQiyinGear.detail_rule_rows` → 接入 `XSkinItemPage.card_data` `detail_sections`（Y 详情展开）与 `XSkinGearDetail` tab 0「── 完整规则 ──」 |
| 状态「圣佑」：`抵挡下次减益` | 抵挡下次可净化的负面状态，不挡伤害（限 1 次） | `XTianqiElementEffects.state_detail(ST_HOLY)` → 接入 `XSkinPartyStatus` 卡片 `detail_sections`（`state_card.fold = true`，Y 详情展开） |
| 技能卡删去单独「折算：」行（DEL-00） | 双攻 ×1.6、敏捷 ×2.4、幸运 ×3.3 折算系数，含「取高」与持续伤害骨毒 | `XTianqiBase.fold_desc_rows` / `fold_dot_note`（经 `XTianqiSkills.desc_lines` 与 `XTianqiWeakAffix._proj_note`）直接乘入卡面「伤害：」行与状态说明倍数中 |
| 七印祭坛主屏精简（DEL-31） | 进里副本耗印钥 1（败则不退）、封存／解封、直取、献祭印屑规则 | 祭坛页 `Y 规则` 弹窗（`XTianqiSkinAltar.rules_lines()`，完整 5 条） |
| 异化工坊列表说明精简（DEL-19） | 耗异化石 1（不退）、原词条不可恢复、返还能量／保留装备 | 操作确认弹窗（`skin_alien_workshop.gd` 与 `alien_workshop.gd` 确认页） |

## 跳过的行名单（避让并发分支／合批后补）

| 避让分支 | 涉及位置 | 跳过的具体内容与原因 |
| --- | --- | --- |
| **T871**（5 输出补强） | `modes/xiyou/tianqi_data/skill_rework.json`（5 人新增／改写技能行）、`modes/xiyou/ui/liuying_help.gd:41` | 跳过 T871 正在改写的新技能行及流萤「自然回合」说明，合批后补 |
| **T881**（普攻等级） | `modes/xiyou/core/tianqi_attack_line.gd:386,391,401-402`、`modes/xiyou/core/tianqi_breaker_weapons.gd:220,531` | SK-16 与 EQ-09 避让 T881，合批后补 |
| **T882 / T883 / T885**（弱者专属批） | `modes/xiyou/tianqi_data/weak_affix_table.json`、`modes/xiyou/tianqi_data/skill_rework.json`、`modes/xiyou/core/tianqi_weak_affix.gd` 中各并发分支新加行 | 仅改本底座已有弱者文案，并发分支新增条目待合批后补 |
| **T884 / T886**（技能 11～13 级与界面） | `modes/xiyou/ui/help_card.gd`、`tianqi_skill_level.gd`、`tianqi_skill_peak.gd`、`skill_peak.json`、`skill_groups.json` | 归 T886，本单不碰 |
| **T893**（技能类别与抬头合并） | `modes/xiyou/tianqi_data/skill_rework.json`、`modes/xiyou/ui/skin/skin_card.gd`、`modes/xiyou/ui/help_card.gd`、`modes/xiyou/core/tianqi_skill_category.gd`、`tianqi_data/skill_groups.json`、`tianqi_data/affix_table.json:1657`、`core/tianqi_runewords.gd:392-394` | 返修按派单严格不碰上述 4 个文件；`affix_table.json` 与 `tianqi_runewords.gd` 中内部枚举键随 T893 一起改 |
| **西游共用不动区** | `core/three_growth.gd`、`core/rimuru.gd`、`entry.gd`、`ui/update_page.gd`、`ui/hang_up_sub_page.gd`、`core/save_transfer.gd` 等 | 守西游档零改动红线，只列不改 |

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XAlienWorkshop.build` / `_core_section` / `_reforge_section` / `_absorb_section` / `_codex_section` / `_make` / `_render_skin` | 调用方 34 处逐处核（`git grep -nE '(^|[^[:alnum:]_])(build|flatten|click)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/alien_workshop.gd' '03_再刷重制_Godot/01_Godot工程/tests/xiyou_*workshop*.gd' '03_再刷重制_Godot/01_Godot工程/tests/xiyou_*36*.gd'`） | 全部启封新文案与两字名目 `kv` 均包在 `XTianqi.active(st)` 或 `skin`（仅启封档开启）守卫内，西游档节点树逐字不变（已由 `xiyou_alien_workshop` 45/45 与 `t892_west_diff` 0 差异验证）；同步更新 `PRIMARY_RE`、`DANGER_RE` 与 `XSkinAlienWorkshop.ask_spec` |
| `XAlienation.details` | 调用方 6 处逐处核（`git grep -nE 'XAlienation\.details[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅在 `XTianqi.active(s)` 下使用两字前缀（`角色：`／`绑定：`／`技能：`／`供体：`）并隐藏原版「适配：」行；西游档完全不变 |
| `XBossStatus.entries` | 调用方 11 处逐处核（`git grep -nE 'XBossStatus\.entries[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 兜底说明改为 `"无说明" if XTianqi.active(XState.current) else "此状态没有文字说明。"`（P2-8），已由 `t892_west_diff` 覆盖无说明状态 2 验证西游档零差异 |
| `XOrbShop.result_page` / `identify_menu` / `identify_detail` / `dismantle_menu` / `dismantle_detail` / `guide` / `set_guide` / `returns_menu` | 调用方 28 处逐处核（`git grep -nE '(result_page|dismantle_menu|set_guide|returns_menu)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 全部新文案均有 `XTianqi.active(s())` 或 `no_legacy()`／`tq_sets`（仅启封开启）守卫，西游档完全不变（已由 `xiyou_orb_shop` 22/22 验证） |
| `XTianqiAffixText.detail_rule_rows` / `_rule_tail` | 调用方 4 处逐处核（`git grep -nE 'detail_rule_rows[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | `_rule_tail` 仅去除 Y 展开「完整规则」中与短行重复的前缀，保留完整补充条件与数字，不改词条数值与判定 |
| `XTianqiAlienGear.affix_view` / `details` | 调用方 14 处逐处核（`git grep -nE 'XTianqiAlienGear\.(affix_view|details)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅在 `XTianqiLine.open_for(s)` 下按 `TQ_AFFIX_TEXT` 返回启封精炼收益／代价，不改共用 `alienation.json`，西游档零影响 |
| `XSkinBattle.reason` / `left_text` / `XSkinBattle2C.GameOverView` / `XSkinOptionsPage` / `XSkinActorWarehousePage` / `XSkinSavePage` / `XSkinPartyPage` / `XSkinPartyStatus` / `XSkinBossStatus` / `XSkinCasinoDialog` / `XSkinStarWarehousePage` / `XTianqiSkinAltar` | 调用方均位于 `XUiSkin.on()`（`XTianqiLine.open_for(XState.current) and XConfig.ui_skin_new()`）分支内 | 仅启封新皮肤生效，西游档不进入新皮肤界面；不改业务逻辑、条件判断与返回值结构 |
| `XSkinCard` / `XHelpCard` / `XStatusPage` / `XInlayBook` / `XGuide` / `XAbyssMerchant` / `XPowerPanel` / `XCharacterHelp` / `XSkinItemPage` / `XSkinShopPage` / `XSkinTemplatePage` | 初稿核查记录见上轮交付，返修未新增无守卫改动（且严守不碰 `help_card.gd` 与 `skin_card.gd`） | 全表西游零差异快照 `WEST_DIFF_COUNT = 0` 复验通过 |

## 验证、扫描与截图对照

- **没跑云端**：按派单与 `T892_返修.md`「整套归合批」，本分支不推云端整套回归。
- **静态校验**：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：通过（退出码 0，134 个脚本、1460 个函数全齐）
- **西游全表零差异对照（对比 `main` 基线 `84b396a73`）**：
  - 用 `git clone --shared --no-checkout` 在 `/private/tmp/t892_west_base` 检出基线 `84b396a73`，两树分别实跑 `tests/t892_west_diff.tscn` 采集全表快照并逐项深比对：
    - 全部说明卡（`XHelpCard.content`＋`skin_card_data`）：**25,730 条**（`Skills` 10,658、`Items` 3,063、`Weapons` 4,004、`Armors` 8,005，非抽样）
    - 全部状态表（`States`）：**2,803 条**
    - 7 名角色 `XStatusPage`（`global_bonuses`、`_resist_ops`、`page_ops(a, 1)`）与 `XGuide.detail_rows`
    - 首领状态面板 `XBossStatus.entries`（含无说明状态 2，验证 P2-8 守卫）
    - 西游档异化工坊节点树 `XAlienWorkshop.flatten` 与 `XAbyssMerchant.draw`
  - 结果：**`WEST_DIFF_COUNT = 0 []`**，逐字不变；临时副本已删除。
- **返修实机截图 26 张逐张审阅**（1280×720 与手机横屏 2340×1080 各 13 张，全部存放在 `00_项目管理/归档/交付截图/t892_r2/`）：
  - 逐张检查截断、重叠、换行、字号、空页、名目对齐、重复标题、说明书腔、异化核收益与代价、属性数字上色、精魂千分位，全部过关：
    - 异化工坊四页＋图鉴：`1280_ws1_equip.jpg`、`1280_ws2_core.jpg`、`1280_ws3_reforge.jpg`、`1280_ws4_absorb.jpg`、`1280_ws5_codex.jpg` 及对应 `phone_ws*.jpg`
    - 装备列表与 Y 展开完整规则：`1280_equip_list.jpg`、`1280_equip_y.jpg` 及对应 `phone_equip_*.jpg`
    - 七印熔炼／兑换失败弹窗：`1280_qiyin_melt_fail.jpg`、`1280_qiyin_exch_fail.jpg` 及对应 `phone_qiyin_*.jpg`
    - 七印祭坛、商店、选项页、全灭画面：`1280_altar.jpg`、`1280_shop.jpg`、`1280_options.jpg`、`1280_gameover.jpg` 及对应 `phone_*.jpg`
  - **精选最能看出变化的 4 张图（供 Kyo 审阅）**：
    1. `00_项目管理/归档/交付截图/t892_r2/1280_ws1_equip.jpg`（异化工坊「异化装备」整屏重排＋属性数字上色）
    2. `00_项目管理/归档/交付截图/t892_r2/1280_ws2_core.jpg`（异化工坊「异化核」页：收益绿／代价橙完整展示）
    3. `00_项目管理/归档/交付截图/t892_r2/1280_ws3_reforge.jpg`（异化工坊「装备重铸」页：多词条重铸／锁条重铸、精魂千分位、属性上色）
    4. `00_项目管理/归档/交付截图/t892_r2/1280_ws4_absorb.jpg`（异化工坊「武器词条吸取」页：满载目标与材料词条、精魂千分位、属性上色）
    （注：装备 Y 展开去重完整规则见 `00_项目管理/归档/交付截图/t892_r2/1280_equip_y.jpg`。）
- **本机实跑专项（`并行测试.py --jobs 1`，共 27 场全部通过）**：
  - 派单必跑 10 场：
    - `xiyou_tianqi_card_cast`: 13/13
    - `xiyou_tianqi_card_cast_2`: **3/3**
    - `xiyou_tianqi_card_cast_3`: 3/3
    - `xiyou_tianqi_card_cast_4`: 3/3
    - `xiyou_tianqi_affix_text`: 39/39
    - `xiyou_help_card_sections`: 35/35
    - `xiyou_tianqi_t703`: 20/20
    - `xiyou_ui_skin_battle`: 69/69
    - `xiyou_ui_skin_shop`: 124/124
    - `xiyou_tianqi_stat_text`: 620/620
  - 直接相关界面／工坊／数据专项 17 场：
    - `xiyou_t361_unslop`: 44/44
    - `xiyou_t367_workshop`: 54/54
    - `xiyou_ui_skin_3a`: 90/90
    - `xiyou_ui_skin_3b`: 42/42
    - `xiyou_ui_skin_card_j`: 114/114
    - `xiyou_ui_skin_card_n`: 99/99
    - `xiyou_ui_skin_card_q`: 131/131
    - `xiyou_ui_skin_hud`: 112/112
    - `xiyou_ui_t360`: 42/42
    - `xiyou_ui_t366`: 35/35
    - `xiyou_alien_workshop`: 45/45
    - `xiyou_orb_shop`: 22/22
    - `xiyou_tianqi_alien_gear`: 57/57
    - `xiyou_tianqi_reforge`: 16/16
    - `xiyou_tianqi_qiyin_equip`: 105/105
    - `xiyou_tianqi_secrets`: 102/102
    - `xiyou_tianqi_weapon_absorb`: 81/81
- **没测的部分**：
  - 未跑云端选测与全量回归（按派单归合批统一跑）。
  - 真机 Windows／Android 实机打包运行未测。

## 本分支提交

- `0158b4641` WIP: T892 第一步 v2.0 已推私密仓，建好 8 屏改前截图工具
- `3a736988c` T892(1/4): 启封界面文字去大白话与冗余清理
- `26eb70dd6` T892(2/4): 启封技能与状态文字规范、去折算行与圣佑展开
- `eb71531f6` T892(3/4): 启封装备养成与工坊文字优化及 Y 展开规则补齐
- `6eef1ba6d` T892(4/4): 启封系统提示去大白话、清向导黑话与掉率及发行空壳登记
- `3d9185801` WIP: T892 修复 tianqi_base 折算正则、商店截图属性及西游档零差异对照脚本
- `0253b015b` WIP: T892 核对补修文案遗漏、还原黄昏的信徒+4~+12防冲突及同步13个测试断言
- `9dea12838` WIP: T892 修商店不足判断 bug 及同步 10 场专项测试断言
- `8ccbe63f4` Merge branch 'main' (0eb78b6bf dev.1095) into luiluu/t892
- `7f04282e2` T892: 完成启封文字优化对照、截图、专项复验与交付单
- `ff40ebb34` Merge branch 'main' into luiluu/t892（合并 main 84b396a73）
- `c98b899c2` WIP: T892 返修 异化工坊整屏重排初版
- `e240da32d` Merge commit 'a97354c99' into luiluu/t892（合并 T888 a97354c99）
- `42e6a4a72` WIP: T892 返修 全部文案与工坊7项微调已落盘，待截图补拍验图与专项回归
- （本交付提交见最终分支头）
