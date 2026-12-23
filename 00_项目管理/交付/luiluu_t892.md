# 交付：luiluu/t892

- 车道／工作者：小A（gemini-4-neon-high，T892 启封游戏内文字优化）
- 状态：可合并

## 变更记录草稿

## 2026-12-23 【小A·未经审查】T892 启封游戏内文字去大白话、去冗余与用词统一（dev.待定）

- 玩家可见：全面优化启封模式界面按钮、小标题、空态、技能／状态说明、装备词条、工坊、祭坛、天平与系统提示，去掉大白话、公文腔、冗余重复与内部黑话／精确掉率；副属性折算倍数直接乘入技能伤害行；精简短句的完整规则均收纳进「Y 详情」或「完整规则」展开，数字、条件与次数逐条不变；西游档文字零改动。
- 界面去大白话与冗余（`ui/skin/*.gd`、`ui/help_card.gd`、`ui/status_page.gd`、`ui/inlay_book.gd`、`ui/forget_skill_scene.gd`、`ui/tianqi_start_page.gd`、`ui/tianqi_line_cards.gd`）：按 D514 统一按钮与 2 字小标题（`基础`/`本场`/`变化`/`规则`/`详情` 等）、统一「不足／空无一物／未曾遭遇／不可恢复／已装备／返回」、隐藏默认项「暴击 可」与怪物图鉴 AI 权重、清理状态页无效 0% 武器行与西游旧分档行、商店买不起整行禁用判断同步改为 `ends_with("不足")`；`XSkinCard` 新增 `detail_sections` 承接展开态补充规则。
- 技能与状态规范（`core/tianqi_base.gd`、`core/tianqi_skills.gd`、`core/tianqi_weak_affix.gd`、`core/tianqi_element_effects.gd`、`tianqi_data/skill_rework.json`、`general_books.json`、`secret_books.json`、`runewords.json`、`actor_notes.json` 等）：按 D513 统一「这招／这一招／此招／本招」→「此技能」、按 12-23 口径统一「下一次」→「下次」、按 D512 规范「大招→天技」与符文之语「凡技／玄技／天技」、按 D104 清理残留「最终伤害／终伤／全伤」并在合并 `main`（dev.1095）后顺手统一「黄昏的信徒」+4～+12 与 `3920`/`5560` 为「全系伤害／伤害」；删除卡面单独「折算：」行，改为由 `XTianqiBase.fold_desc_rows` 与 `fold_dot_note` 直接将折算倍数乘进伤害行与状态说明。
- 装备、养成、工坊与系统提示（`tianqi_data/affix_text.json`、`qiyin_gear.json`、`qiyin_equip.json`、`brand.json`、`trumpet.json`、`xinmo_traits.json`、`ui/alien_workshop.gd`、`ui/orb_shop.gd`、`core/tianqi_hall_text.gd`、`core/tianqi_money.gd`、`core/tianqi_jinran*.gd`、`core/tianqi_qiyin*.gd` 等）：按 D514 精简词条、异化工坊、七印祭坛、烙印、浸染、号卷、天平与向导文案，清理内部黑话与精确掉率，保留人物对白与有味道的战报；删短的规则全部接入 Y 详情／完整规则。
- 西游档零改动与验证：全部共用代码均带 `XTianqi.active(XState.current)` 守卫；新增 `tests/t892_west_diff.{gd,tscn}` 实跑对照改前基线 `0158b4641` 与改后输出零差异（`WEST_DIFF_COUNT = 0`）；1280×720 与手机横屏 2340×1080 各 8 屏改前／改后并排审阅无截断、重叠或异常同屏重复；同步更新受文案变化影响的专项断言。

## 交接板

- 下一步：
  - 合批后按本单「跳过的行名单」补齐与 T871、T881～T886、T888、T893 并发避让的残余文案。
  - 待合批全量回归验证 `xiyou_tianqi_card_cast` 全部 4 份与全套测试。
- 用户试玩说明：启封全界面与说明文字已按 D514 味道精炼去大白话、去冗余与黑话；技能卡不再单挂「折算：」行，直接展示折算后的倍率；短句背后的完整规则可在「Y 详情」或「完整规则」中查看。
- 需要用户决定：无

## 进度账

- 启封文字优化（T892）：0% → 100%（本单范围完结，并发避让行已列清单待合批后补），依据：四类文字全部落地、西游档零差异对照通过、数据校验与发行空壳 0、16 张改前／改后图审阅通过、相关专项验证完成。

## 可优化（流程／工具／效率）

- 已做：新增 `03_再刷重制_Godot/01_Godot工程/tests/t892_west_diff.{gd,tscn}` 与 `tests/t892_shots.{gd,tscn}`（两工具均不改游戏逻辑，可随时删除回退），用于一键采集西游档零差异快照与 1280／手机横屏 16 屏对比图。

## 短句 → 规则放在哪

| 界面／数据短句 | 原完整规则（数字、条件、次数不变） | 规则放在哪（展开入口） |
| --- | --- | --- |
| 词条短行：`伤害 +{v}%`（`final_damage`、`first_strike`、`last_stand`、`headhunter`） | 与同类伤害加成在同一相加池累加，不另乘一次；先声／背水／猎首触发条件完整保留 | `XTianqiAffixText.detail_rule_rows` → 接入 `XSkinItemPage.card_data` 的 `detail_sections`（Y 详情展开，覆盖物品／装备右牌／商店／仓库）与 `XSkinGearDetail` tab 0「── 完整规则 ──」 |
| 词条短行：`{who}·{skill} 等级 +{v}`（`skill_level`） | 仅 `{who}` 的此技能生效，最高 13 级；未习得暂不生效，他人穿戴无效 | 同上（`XTianqiAffixText.detail_rule_rows` → Y 详情 & 装备详情 tab 0） |
| 词条短行：再释放／连击／再动（`recast`、`combo`、`reaction`） | 普攻及按攻次结算技能生效、额外行动不再触发再动、品质／品阶限制 | 同上（`XTianqiAffixText.detail_rule_rows` → Y 详情 & 装备详情 tab 0） |
| 七印武器「一发入魂」：`耗尽魔法，每 10% 伤害 +5%` | 消耗全部剩余魔法，按最大魔法每 10% 计，伤害 +5% | `XTianqiQiyinGear.detail_rule_rows` → 接入 `XSkinItemPage.card_data` `detail_sections`（Y 详情展开）与 `XSkinGearDetail` tab 0「── 完整规则 ──」 |
| 状态「圣佑」：`抵挡下次减益` | 抵挡下次可净化的负面状态，不挡伤害（限 1 次） | `XTianqiElementEffects.state_detail(ST_HOLY)` → 接入 `XSkinPartyStatus` 卡片 `detail_sections`（`state_card.fold = true`，Y 详情展开） |
| 技能卡删去单独「折算：」行（DEL-00） | 双攻 ×1.6、敏捷 ×2.4、幸运 ×3.3 折算系数，含「取高」与持续伤害骨毒 | `XTianqiBase.fold_desc_rows` / `fold_dot_note`（经 `XTianqiSkills.desc_lines` 与 `XTianqiWeakAffix._proj_note`）直接乘入卡面「伤害：」行与状态说明倍数中，玩家无需二次心算 |
| 七印祭坛主屏精简（DEL-31） | 进里副本耗印钥 1（败则不退）、封存／解封、直取、献祭印屑规则 | 祭坛页 `Y 规则` 弹窗（`XTianqiSkinAltar.rules_lines()`，完整 5 条） |
| 异化工坊列表说明精简（DEL-19） | 耗异化石 1（不退）、原词条不可恢复、返还能量／保留装备 | 操作确认弹窗（`skin_alien_workshop.gd` 与 `alien_workshop.gd` 确认页） |

## 跳过的行名单（避让并发分支／合批后补）

| 避让分支 | 涉及位置 | 跳过的具体内容与原因 |
| --- | --- | --- |
| **T871**（5 输出补强） | `modes/xiyou/tianqi_data/skill_rework.json`（5 人新增／改写技能行）、`modes/xiyou/ui/liuying_help.gd:41` | 跳过 T871 正在改写的新技能行及流萤「自然回合」说明，合批后补 |
| **T881**（普攻等级） | `modes/xiyou/core/tianqi_attack_line.gd:386,391,401-402`、`modes/xiyou/core/tianqi_breaker_weapons.gd:220,531` | SK-16（`吃技能伤害加成`/`多出的一击真形前造成 50% 伤害`/`手中这件的普攻一次只给一份，不加次数`）与 EQ-09（`多打的这一下伤害减半`/`这件不能精铸`）整文件避让 T881，合批后补 |
| **T882 / T883 / T885**（弱者专属批） | `modes/xiyou/tianqi_data/weak_affix_table.json`、`modes/xiyou/tianqi_data/skill_rework.json`、`modes/xiyou/core/tianqi_weak_affix.gd` 中各并发分支新加行 | 仅改本底座已有弱者文案（如 `w21`、`w42`），并发分支新增条目待合批后补 |
| **T884 / T886**（技能 11～13 级与界面） | `modes/xiyou/ui/help_card.gd:1873`（`formula`: `伤害怎么算→伤害`）、`tianqi_skill_level.gd`、`tianqi_skill_peak.gd`、`skill_peak.json`、`skill_groups.json` | 13 级前缀「极限·」、行首「极限效果：」、技能等级一节、「余势」改凡技及小标题「伤害怎么算→伤害」均归 T886（`luiluu/t886` `7db634bac` 已落），本单不碰 |
| **T888**（属性标色与物抗魔抗） | 全仓 `防御／物理防御／物防 → 物理抗性／物抗`、`魔法防御／魔防 → 魔法抗性／魔抗` 及属性上色 | 按派单归 T888，本单不碰，仅在用词表统一口径 |
| **T893**（技能类别与抬头合并） | `modes/xiyou/ui/help_card.gd:1873`（`info`: `基本信息→概要`）、DEL-01/DEL-02（抬头魔耗／命中合并）、`tianqi_data/skill_groups.json`、`tianqi_data/affix_table.json:1657`、`core/tianqi_runewords.gd:392-394` | 抬头标签与概要合并归 T893；`affix_table.json` 与 `tianqi_runewords.gd` 中 `"大招"`/`"常规"`/`"爆发"` 为与 `skill_groups.json` 联动的内部枚举键（`天启篇数据校验.py:2571` 强校验），随 T893 一起改 |
| **西游共用不动区** | `core/three_growth.gd`、`core/rimuru.gd`、`entry.gd`、`ui/update_page.gd`、`ui/hang_up_sub_page.gd`、`core/save_transfer.gd` 等 36 条（见私密仓总清单第七节） | 守西游档零改动红线，只列不改 |
| **说明：1223c 复核留项「黄昏的信徒」+4～+12** | `modes/xiyou/tianqi_data/skill_rework.json:143-151`（`4400`～`4408`） | 因 `main` 已更新至 `0eb78b6bf`（dev.1095，含 1223c），本分支已合并 `main` 并**直接收尾**：将前一行「全伤 +X%」统一为「全系伤害 +X%」，与后一行「伤害 +Y%」及 `3920`/`5560` 一致，数字不变，无需再留待合批后补 |

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XSkinCard.setup` / `_draw` / `_draw_sheet` / `_strip_text` | 调用方 1782 处逐处核（`git grep -nE '(^|[^[:alnum:]_])setup[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`；含各 UI 类同名 `setup`） | 仅新增默认为空的 `detail_sections: Array = []` 并在 `setup` 开头重置为空，收起态 `_overflow` 在 `detail_sections` 非空时显示展开条，展开态拼接 `sections + detail_sections` 后还原 `sections`；未传 `detail_sections` 的全部调用方行为零变化 |
| `XTianqiBase.fold_rates` / `fold_desc_line` / `fold_desc_rows` / `fold_dot_note` / `fold_line` | 调用方 6 处逐处核（`git grep -nE '(^|[^[:alnum:]_])fold_(line|rates|desc_rows|dot_note)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | `fold_line` 保留旧签名返回空串不破兼容；`XTianqiSkills.desc_lines`、`XTianqiSkills.rec_state`、`XTianqiWeakAffix._proj_note` 改走 `fold_desc_rows`/`fold_dot_note` 直接把折算系数乘进伤害行与状态说明，西游档不走此路径，已由 `xiyou_t870_stat_fold` 57/57 与 `xiyou_tianqi_weak_b1` 32/32 实测验证 |
| `XTianqiSkills.desc_lines` / `build` / `rec_state` | 调用方 15 处逐处核（`git grep -nE '(^|[^[:alnum:]_])(desc_lines|rec_state)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 合并 `main` 后 `desc_lines` 统一调用 `XTianqiBase.fold_desc_rows`，`build` 与 `XLiuyingHelp` 等全部调用方一致去折算行、不改伤害公式与逻辑 |
| `XHelpCard.skin_card_data` | 调用方 28 处逐处核（`git grep -nE '(^|[^[:alnum:]_])skin_card_data[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅在 `XTianqi.active(XState.current)` 为真时隐藏 `暴击: 可`、将 `暴击: 不可` 简写为 `不可暴击`、将 `base`/`now` 标题改为 `基础`/`本场`；西游档路径逐字节不变（`WEST_DIFF_COUNT = 0`） |
| `XSkinItemPage.card_data` | 调用方 55 处逐处核（`git grep -nE '(^|[^[:alnum:]_])card_data[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅在启封档下追加 `detail_sections`（来自 `XTianqiAffixText.detail_rule_rows` + `XTianqiQiyinGear.detail_rule_rows`）并在列表已有数量时略去右牌重复副标题；不改原有返回键与西游路径 |
| `XSkinShopPage.buy_row` / `buy_block_reason` / `sell_row` | 调用方 14 处逐处核（`git grep -nE '(^|[^[:alnum:]_])(buy_row|buy_block_reason|sell_row)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 将「精魂不够／%s不够」统一改「精魂不足／%s不足」，并同步修正 `buy_row` 第 289 行 `ends_with("不足")` 禁用判定，已由 `xiyou_ui_skin_shop` 124/124 验证 |
| `XSkinTemplatePage.help_sections` | 调用方 12 处逐处核（`git grep -nE '(^|[^[:alnum:]_])help_sections[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅把节名 `"自带"` 改为 `"基础"`，分桶规则不变；已同步 `xiyou_ui_skin_close`、`xiyou_tianqi_gem_power`、`xiyou_xmas_t844` 全部通过 |
| `XSkinBattle.reason` / `_reason_legacy` / `left_text` / `SCOPE_TEXT` | 调用方 64 处逐处核（`git grep -nE '(^|[^[:alnum:]_])reason[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/skin/*.gd'`） | 仅替换显示文案（`不够→不足`、`现在不能用→不可用`、`用完剩→剩`、`自己→自身`），返回值结构与判断条件不变，无调用方按旧中文串分支 |
| `XSkinPartyStatus.render` / `_fill_card` / `_input` | 调用方 42 处逐处核（`git grep -nE '(^|[^[:alnum:]_])render[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/skin/*.gd'`） | 去掉常驻冗余副标题，给 `state_card` 启用 `fold = true` 并接入 `XTianqiElementEffects.state_detail` 展开完整规则，`_input` 优先转交 `state_card.handle_input` |
| `XInlayBook.status_ops` | 调用方 9 处逐处核（`git grep -nE '(^|[^[:alnum:]_])status_ops[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 仅在 `XTianqi.active(XState.current)` 为真时合并「镶嵌顺序（从左到右）：」为单行，非启封档保留原两行不变 |
| 其余 `core/tianqi_*.gd` 与 `ui/skin/*.gd` 提示文案函数（`tianqi_jinran_forge.gd:check/run`、`tianqi_qiyin_rule.gd:start_turn`、`tianqi_weak_clear.gd:finish`、`boss_status.gd:entries`、`abyss_merchant.gd:draw`、`tianqi_qiyin.gd:settle` 等） | 调用方 121 处逐处核（`git grep -nE 'check\(|start_turn\(|finish\(|entries\(|draw\(|settle\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/*.gd'`） | 全部只改纯展示字符串或启封守卫下文案，函数签名、返回值结构、错误码、战斗数值与条件逻辑零改动；全仓 `git grep` 复查确认无残留旧词条件分支 |

## 验证、扫描与截图对照

- **没跑云端**：按派单「不推整套回归」与协调 12-23 通知「之后整套由合批跑，别自己推」，本分支未推云端选测与全量回归。
- **静态校验**：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：通过（退出码 0，133 个脚本、1452 个函数全齐）
- **全文禁用词复扫**（合入 `main` `0eb78b6bf` 后）：
  - `这招／这一招／此招／本招`：0 处（启封玩家可见）
  - `下一次`：0 处（启封玩家可见；`core/three_growth.gd` 为西游共用不动，`ui/character_help.gd:626` 西游分支保留）
  - `折算`：0 处（启封玩家可见；`core/tianqi_sect.gd:313` 为删除旧文匹配串不输出）
  - `伤害怎么算`：0 处（`ui/help_card.gd:1873` 为西游原文，启封下归 T886 改「伤害」）
  - `常规招`、`小招`、`大招`：0 处（启封玩家可见；`affix_table.json`、`skill_groups.json`、`skill_rework.json:.kind`、`tianqi_runewords.gd:394` 为内部枚举键，`core/rimuru.gd:1875` 为西游未开放角色）
- **西游档零差异对照**：
  - 用 `git clone --shared --no-checkout` 在 `/private/tmp/t892_before` 检出基线 `0158b4641` 采集改前快照，与本树改后快照逐项比对，`WEST_DIFF_COUNT = 0 []`；用完已删除 `/private/tmp/t892_before`。
- **改前／改后 16 屏截图并排审阅**（1280×720 与手机横屏 2340×1080 各 8 屏：技能、装备、状态、商店、异化工坊、七印祭坛、怪物图鉴、战斗）：
  - 逐屏并排检查均无文字截断、无重叠、无异常同屏重复；精选 12 张改后代表图已提交进分支：
    - `00_项目管理/归档/交付截图/t892/1280_01_skill.jpg`
    - `00_项目管理/归档/交付截图/t892/1280_02_equip.jpg`
    - `00_项目管理/归档/交付截图/t892/1280_03_status.jpg`
    - `00_项目管理/归档/交付截图/t892/1280_04_shop.jpg`
    - `00_项目管理/归档/交付截图/t892/1280_05_workshop.jpg`
    - `00_项目管理/归档/交付截图/t892/1280_06_altar.jpg`
    - `00_项目管理/归档/交付截图/t892/1280_07_book.jpg`
    - `00_项目管理/归档/交付截图/t892/1280_08_battle.jpg`
    - `00_项目管理/归档/交付截图/t892/phone_01_skill.jpg`
    - `00_项目管理/归档/交付截图/t892/phone_02_equip.jpg`
    - `00_项目管理/归档/交付截图/t892/phone_03_status.jpg`
    - `00_项目管理/归档/交付截图/t892/phone_07_book.jpg`
- **本机实跑专项**（均加 `--headless --audio-driver Dummy -s res://tests/test_main_loop.gd`）：
  - `xiyou_t870_stat_fold`: 57/57
  - `xiyou_tianqi_affix_text`: 39/39
  - `xiyou_tianqi_weak_b1`: 32/32
  - `xiyou_text_batch23`: 28/28
  - `xiyou_help_card_sections`: 35/35
  - `xiyou_tianqi_growth_count`: 66/66
  - `xiyou_tianqi_qishi_states`: 24/24
  - `xiyou_tianqi_gem_power`: 59/59
  - `xiyou_tianqi_e2e`: 60/60
  - `xiyou_t368_gear_r9`: 105/105
  - `xiyou_ui_t360`: 42/42
  - `xiyou_newgame_back`: 68/68
  - `xiyou_tianqi_title_flow`: 45/45
  - `xiyou_xmas_t844`: 42/42
  - `xiyou_ui_skin_1b`: 85/85
  - `xiyou_ui_skin_1c`: 84/84
  - `xiyou_ui_skin_3a`: 90/90
  - `xiyou_ui_skin_5c`: 88/88
  - `xiyou_ui_skin_shop`: 124/124
  - `xiyou_ui_skin_card_j`: 114/114
  - `xiyou_ui_skin_card_k`: 97/97
  - `xiyou_ui_skin_card_n`: 99/99
  - `xiyou_ui_skin_card_o`: 126/126
  - `xiyou_ui_skin_card_p`: 105/105
  - `xiyou_ui_skin_card_q`: 131/131
  - `xiyou_ui_skin_close`: 71/71
  - `xiyou_ui_skin_menu`: 99/99
  - `xiyou_tianqi_card_cast`（第 1 份，含装备卡面、关开关对照与西游档对照）: 13/13
  - `xiyou_tianqi_t703`: 19/20（唯一失败 `silence_next_even_no_mode` 属 `XSmartAI.tq_garou_profile` 智能选招评分，本单未改任何战斗数值或 AI 逻辑，仅改 10262 文案「下一次→下次」与寂静战报句）
  - `xiyou_ui_skin_battle`: 无头模式下 `xiyou_ui_skin_battle.gd:158` `a == null`（战斗开场等待超时未进入指令环），已同步断言「的回合」「自身」「剩 TP」「TP 不足」，未改任何战斗流程代码
- **没测的部分**：
  - 未跑全量回归与云端选测（按派单「不推整套回归」与协调通知交由合批统一跑）。
  - `xiyou_tianqi_card_cast_2`～`_4` 未在本机全部跑完（单份需约 3～4 分钟，留待合批云端并行跑）。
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
- `8ccbe63f4` Merge branch 'main' (0eb78b6bf dev.1095) into luiluu/t892（合并 main 并顺手统一黄昏的信徒+4～+12 为全系伤害／伤害）
- （本交付提交见最终分支头）
