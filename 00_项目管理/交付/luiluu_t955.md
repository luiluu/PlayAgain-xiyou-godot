# 交付：luiluu/t955

- 车道／工作者：T955 启封「减益」与「异常」统一叫法＋饮血 20% 封顶文案（小A，gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·天启篇·未经审查】T955 启封「减益」与「异常」用词统一、常驻负面归常驻页签保留负面色及饮血 20% 封顶补句（dev.待定）

- 玩家可见：启封状态栏、技能卡、装备卡、词条、规则说明与战报统一以「减益」作负面总称、「净化」清减益、「驱散」清增益、「元素异常」专指十系元素负面；「异常抵抗／异常抗性」更名为「减益抵抗／减益抗性」；不可净化的常驻负面在启封状态栏归入「常驻」页签并保持负面色与「不可净化」标记；名刀 饮血装备卡补写单次施放至多回复最大生命 20%，吸血词条详情与装备卡 Y 展开补全每段 10%、单次施放合计 20% 两层封顶。
- 基线：先并入 `batch/qifeng-1226g`（`da062f077`），只动启封显示与文案，西游档零变动，战斗判定逻辑零修改。
- 四处拍板落表：
  1. 方案 A 全库落表：`modes/xiyou/tianqi_data/`（`affix_table.json`、`affix_text.json`、`abyss_weapons.json`、`breaker_weapons.json`、`suit_template.json`、`brand.json`、`qiyin_altar.json`、`qiyin_gear.json`、`weak_affix_table.json`、`skill_rework.json`）与 `modes/xiyou/{core,battle,ui}/` 全部启封玩家可见字符串与战报统一用词；按代码实际口径写清白印 4 件套（能力减益或七印减益）与 `target_states` 招式（减益状态）；流萤击破印记等不可净化处改为「不可净化」；重导 `03_再刷重制_Godot/04_验证/T893_技能类别/全技能面板导出.tsv` 归零通过。
  2. 「异常抵抗／异常抗性」统一更名为「减益抵抗／减益抗性」（词条、装备卡通用槽、套装模板、宝珠曜岳、`stat_text.gd` 着色同步兼容）。
  3. 启封状态栏与弹窗（`side_status.gd`、`party_status_panel.gd`、`skin_party_status.gd`、`boss_status_panel.gd`、`skin_boss_status.gd`、`tianqi_state_tip.gd`）：页签改为「减益／增益／常驻／全部」；不可净化的常驻负面（`<Permanent>` 等）归「常驻」页签，通过 `XSideStatus.is_negative_kind` 保持负面色（`XUiSkin.DOWN` / `COL_DEBUFF`），列表副标题与状态弹窗明确标「不可净化」；顺手修复启封元素异常 `10940 灼烧`、`10942 冰冻` 在 `_tianqi_raw_kind` 原本漏入「增益」的纯 UI 分类偏差。西游档全程走原分支，零差异。
  4. 吸血词条与名刀 饮血：`affix_text.json` 的 `lifesteal` 短行不加括号，详述与装备卡 Y 展开（`tianqi_affix_text.gd`）动态读 `damage_ledger.json` 写全每段 10%、单次施放合计 20% 两层封顶，配开关 `XTianqiAffixText.LIFESTEAL_CAST_CAP_TEXT`；名刀 饮血（`W466`）装备卡（`tianqi_gear_card.gd` 与 `skill_rework.json`）补写「单次施放至多回复最大生命的 20%」，配开关 `XTianqiGearCard.WEAPON_STEAL_CAP_TEXT`；同步更新 `03_转换工具/天启篇数据校验.py`。
- 工具回归守卫：新增 `07_开发环境/启封用词扫描.py`、`07_开发环境/启封用词豁免.json`、`07_开发环境/测试启封用词扫描.py`，接入 `07_开发环境/工具回归.py` 与 `07_开发环境/检查.sh`（guards 与 tools 组）。

## 交接板

- 下一步：等 T956、T957、T962 合入 `main` 后，再跑一次 `python3 03_再刷重制_Godot/07_开发环境/启封用词扫描.py` 补扫它们新增或修改的文本（见下方「等 T956／T957／T962 合了再扫清单」）。
- 用户试玩说明：启封所有状态页签、技能卡、装备卡、词条与规则条已统一叫「减益／净化／元素异常」，状态栏里归在「常驻」页签的红橙色状态均为不可净化的常驻负面；名刀 饮血与吸血词条详情已写清 20% 单次施放回血封顶。
- 需要用户决定：无（四处均已按拍板落地）。

## 进度账

- 启封用词统一（T955）：方案 100% → 落表与回归守卫 100%，全库扫描 0 未豁免、专项与直接相关 10 场全绿、西游档零差异。

## 可优化（流程／工具／效率）

- 已做：新增 `07_开发环境/启封用词扫描.py`＋`启封用词豁免.json`＋`测试启封用词扫描.py` 并接入 `工具回归.py` 与 `检查.sh`，后续启封再出现「异常状态」「驱散减益」「清除减益」「异常抵抗」等旧词即自动报红，「元素异常」自动放行（回退：删去三文件并撤回 `工具回归.py`／`检查.sh` 两行）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XSideStatus.state_kind` | 18 处（`git grep -nE '[^[:alnum:]_]state_kind[[:space:]]*\(' -- '*.gd'`） | 西游档走原分支返回「异常／增益／常驻」不变；启封档在 `TIANQI_DEBUFF_TAB=true` 时返回「减益／增益／常驻」并将常驻负面归「常驻」，所有启封调用方及旧测试均已核对同步 |
| `XSideStatus.TIANQI_DEBUFF_TAB` | 11 处（`git grep -n 'TIANQI_DEBUFF_TAB' -- '*.gd'`） | 新增启封纯 UI 回退开关，默认 `true`，设 `false` 回退旧「异常」页签；已在 `xiyou_t955_debuff_terms` 覆盖回退支 |
| `XPartyStatusPanel.rows_for` | 35 处（`git grep -nE '[^[:alnum:]_]rows_for[[:space:]]*\(' -- '*.gd'`） | 新增只读字段 `negative` 供负面色渲染；西游档 `kind` 仍为「异常」，`xiyou_party_status_panel` 19/19 与 `xiyou_ui_skin_hud` 112/112 零差异通过 |
| `XSkinPartyStatusPanel.meta_text` | 6 处（`git grep -nE '[^[:alnum:]_]meta_text[[:space:]]*\(' -- '*.gd'`） | 启封下改调 `XTianqiElementEffects.cleanseable_debuff`（两路净化任一命中即算可净化），常驻负面去重为「常驻 · 不可净化」，减益页签仅对真正不可净化的 18 个例外补「· 不可净化」；西游档原样不变 |
| `XTianqiGearCard.attack_rows` / `WEAPON_STEAL_CAP_TEXT` | 2 处 / 2 处（`git grep -nE '[^[:alnum:]_]attack_rows[[:space:]]*\(' -- '*.gd'`） | 仅在启封且 `WEAPON_STEAL_CAP_TEXT`、`WEAPON_STEAL_CAP`、`CAPS_V16` 均开时为 `CAPPED_STEAL_SKILLS`（`S344`）补 20% 封顶句；已测回退支 |
| `XTianqiAffixText.detail` / `detail_rule_rows` / `LIFESTEAL_CAST_CAP_TEXT` | 13 处 / 7 处 / 3 处（`git grep -nE '[^[:alnum:]_]detail_rule_rows[[:space:]]*\(' -- '*.gd'`） | 为 `lifesteal` 填充 `{cast_cap}` 并接入装备卡 Y 展开；`LIFESTEAL_CAST_CAP_TEXT=false` 时回退旧单层提示且不进 Y 展开；已测回退支 |
| `XTianqiStateTip.state_color` / `cleanse_text` | 5 处 / 3 处（`git grep -nE '[^[:alnum:]_]cleanse_text[[:space:]]*\(' -- '*.gd'`） | `state_color` 改读 `XSideStatus.is_negative_kind`；`cleanse_text` 改读 `XTianqiElementEffects.cleanseable_debuff`（两路净化任一命中标「可净化」，否则负面标「不可净化」）；远离 T957 修改行 |
| `XTianqiSuits.cleanseable_debuff` / `cleanse_one_debuff` | 8 处 / 8 处（`git grep -nE '[^[:alnum:]_]cleanseable_debuff[[:space:]]*\(' -- '*.gd'`、`git grep -nE '[^[:alnum:]_]cleanse_one_debuff[[:space:]]*\(' -- '*.gd'`） | 将 `cleanse_one_debuff` 内的状态级判定抽成只读 `XTianqiSuits.cleanseable_debuff(id)` 供战斗净化与界面展示共用，原有净化行为一处不变 |
| `XTianqiElementEffects.cleanseable_debuff` / `state_detail` | 8 处 / 7 处（`git grep -nE '[^[:alnum:]_]cleanseable_debuff[[:space:]]*\(' -- '*.gd'`、`git grep -nE '[^[:alnum:]_]state_detail[[:space:]]*\(' -- '*.gd'`） | 新增只读合并判断 `removable_debuff(id) or XTianqiSuits.cleanseable_debuff(id)` 给 `meta_text` 与 `cleanse_text` 共用（已过 `发行空壳.py check`）；圣佑详情「负面状态」改「减益」 |
| `XThreeGrowth.relic_lines` | 2 处（`git grep -nE '[^[:alnum:]_]relic_lines[[:space:]]*\(' -- '*.gd'`） | 西游档原句零改动；启封档运行时将「可净化的负面状态」转为「减益」 |

## 验收明细

### 1. 六大场景各 3 处实取文本对照

| 场景 | 位置 | 改前 | 改后（实跑验证） |
| --- | --- | --- | --- |
| 1. 技能卡 | `S4845 三魔术*火` | 目标每有1个异常状态 +10% | 目标每有 1 种减益状态 +10% |
| 1. 技能卡 | `S5691 穹极` | 效果：清除自身减益 | 效果：净化自身减益 |
| 1. 技能卡 | `S10624 模组-偏时迸发` / 芙空红光活性 | 不可驱散 / 免疫属性异常状态 | 不可净化 / 免疫元素异常 |
| 2. 装备卡 | 深渊武器 6 号 | 每令敌人新受 1 种异常或减益 | 每令敌人新受 1 种减益 |
| 2. 装备卡 | 破阵 19 号清净杖 / 九天玄女套 | 驱散…1 个可驱散减益 / 免疫诅咒类异常 | 净化自身或随机 1 名队友 1 个减益 / 免疫诅咒减益 |
| 2. 装备卡 | 名刀 饮血 `W466` / 白印 4 件套 | 吸取造成伤害的 450% 生命 / 每有一种减益 | 吸取造成伤害的 450% 生命，单次施放至多回复最大生命的 20% / 目标每有 1 种能力减益或七印减益（疫、降抗、少动） |
| 3. 词条 | 减益抵抗 `state_resist` | 异常抵抗 / 被施加异常的概率 −15% | 减益抵抗 / 减益抵抗 +15% / 被施加减益的概率 −15%。 |
| 3. 词条 | 吸血 `lifesteal`（短行＋详情＋Y 展开） | 单次回复不超过自身最大生命的 10% | 短行：`造成伤害的 6% 回复生命`（无括号）；详述／Y 展开：`每段至多回复最大生命的 10%，单次施放合计至多回复最大生命的 20%` |
| 3. 词条 | 宝珠曜岳 / 烙印涤尘 | 异常抗性 / 解除自身 1 个减益 | 减益抗性 / 净化自身 1 个减益 |
| 4. 状态弹窗与状态栏 | 我方状态页 `XSkinPartyStatusPanel` | 页签「异常 / 增益 / 常驻 / 全部」 | 页签「减益 / 增益 / 常驻 / 全部」；常驻负面（401 头封印、583 不详）归「常驻」页签，红橙色＋「常驻 · 不可净化」 |
| 4. 状态弹窗与状态栏 | 首领状态窗 `XSkinBossStatus` | `异常 N` / `无异常` | `减益 N` / `无减益`（西游档保留原字） |
| 4. 状态弹窗与状态栏 | 状态弹窗 `XTianqiStateTip`（圣佑／头封印） | 圣佑：可净化的负面状态 | 圣佑：可净化的减益；头封印：`常驻`＋负面色 `COL_DEBUFF`＋`净化：不可净化` |
| 5. 规则说明 | 七印白印·不愈 | 减益不会到期，只能驱散。 | 减益不会到期，只能净化。 |
| 5. 规则说明 | 战争线战意化形 | 再动时清除减益。 | 再动时净化 1 个减益。 |
| 5. 规则说明 | 瘟疫线疫源战报 | 减益没解掉 / 被清掉的减益 | 减益未能净化 / 被净化的减益 |
| 6. 帮助与三法宝 | 璇 60 级进化 `XThreeGrowth.relic_lines` | 额外净化一个可净化的负面状态 | 启封：`额外净化一个减益`；西游档保留原句 |
| 6. 帮助与三法宝 | 咩咩子咆哮技能与战报 | 解除自身负面状态 / 挣脱了身上的异常状态 | 净化自身减益 / 净化了身上的减益 |
| 6. 帮助与三法宝 | 弱者词条 `w19` / `w9` | 所附异常 / 代受异常后 | 所附减益 / 代受控制后 |

### 2. 减益页签净化审计与例外清单（实跑 `xiyou_t955_debuff_terms`）

- 启封「减益」页签共 **572** 个状态（含 11 个启封元素负面），其中 `<Permanent>` 常驻负面泄漏 **0** 个（140 个常驻负面已全部归入「常驻」页签并保留负面色）。
- 其中 **508** 个直接满足 `XTianqiElementEffects.removable_debuff`（圣佑／通用净化均可净）；另有 **46** 个仅满足 `XTianqiSuits.cleanseable_debuff`（由 `XTianqiSuits.cleanse_one_debuff` 抽出的同一只读判定，供九天玄女 5 件／奈叶穹极／境支涤尘与界面共用，战斗净化行为一处不变）。
- 返修 1 已新增只读合并判断 `XTianqiElementEffects.cleanseable_debuff(id) = removable_debuff(id) or XTianqiSuits.cleanseable_debuff(id)`，接入 `XSkinPartyStatusPanel.meta_text` 与 `XTianqiStateTip.cleanse_text`（无论穿没穿套装，文字只分「可净化／不可净化」）。
- **真正例外（18 个，非 `<Permanent>` 且两路净化均不命中；`xiyou_t955_debuff_terms` 已写死名单断言，先看它红：`tip_unpurgable=64`、`meta_unpurgable=64` 多标 46 个，改完后全绿：`tip_unpurgable=18`、`meta_unpurgable=18`，且 46 个逐个真调 `XTianqiSuits.cleanse_one_debuff` 全部去掉、18 个逐个真调均去不掉）**：`28 过冷`、`53 重伤`、`106 霸道真气`、`108 三昧真火`、`135 出血`、`243 火海`、`347 锋芒`、`365 割裂`、`460 死亡之眼`、`702 冥莲侵蚀`、`786 旋月`、`833 枪管冷却`、`1400 经验乘零`、`1423 欠债`、`2627 集真赤`、`2628 霜痕`、`2629 月隙`、`2787 击破印记`。

### 2B. 改了意思的两类文案代码依据核对（返修 1 补全）

1. **「代受异常」→「代受控制」（`modes/xiyou/tianqi_data/weak_affix_table.json` `w9` 罗琳「无异凡人」`proj.3641`／`proj.4808`）**
   - 代码依据：`XTianqiWeakB3B.bears(b, id)`（`modes/xiyou/core/tianqi_weak_b3b.gd:125-141`）通过 `_at("w9", "states", id)` 仅拦截 `weak_affix_table.json` 中 `w9.b3b.states = [7, 8, 9]`：
     - `7 愤怒`（`restriction: 1`，只能使用普通攻击）
     - `8 混乱`（`restriction: 2`，不分敌我）
     - `9 魅惑`（`restriction: 3`，会攻击队友）
   - 核对结论：3 个状态全为行动限制类控制状态（且 `w9.card` 与 `proj.31` 均明写「魅惑、混乱、愤怒」），不代受其他减益或持续伤害；改「代受控制」与代码完全吻合，无需改字。
2. **「目标每有 1 种减益状态」及同类按目标减益计数文案**
   - 技能卡 `target_states`（`modes/xiyou/tianqi_data/skill_rework.json`：`4845/4846/4847/6928/6929/6930` 三魔术、`5455/5926` 圣化矛术*极、`2386` 三重气元拳、`10171` 紫电双斩、`5928` 头套给你薅一地、`5935` 这一脚~踢出整个盛夏，及相关被动 `1764/5453/5467/5925/6926`）：
     - 代码依据：`XTianqiSkills._cond(c, a, b)` 的 `"target_states"` 分支（`modes/xiyou/core/tianqi_skills.gd:1661-1666`）→ `XSmartAI.harmful_state(id)`（`modes/xiyou/battle/smart_ai.gd:672`）→ `XBattleEval.harmful_state(id)`（`modes/xiyou/battle/battle_eval.gd:131-145`）。
     - 实际所数状态：仅遍历目标去重后的 `b.state_ids`（每个状态 ID 计 1 种；**不数** `b.buffs[i] < 0` 的能力值弱化），满足任一即计入：① `<BuffType:...>` 含 `减益|异常|削弱|debuff|诅咒|毒|破甲|封印|眩晕`（含 `增益|强化|buff` 则排除）；② `restriction > 0`（行动限制）；③ `traits` 含能力倍率 `code 21 < 1.0` 或追加能力 `code 22 < 0.0`；④ 状态名含 `中毒|诅咒|流血|灼伤|眩晕|沉默|封印|虚弱|破甲|麻痹|失明`。其中 `5928`／`5935` 同时配 `self_states`（`a.state_ids.size()`，数自身全部状态）与 `target_states`（数目标上述减益状态）。
     - 核对结论：因只数去重状态 ID、不数能力弱化，写「目标每有 1 种减益状态」（及 `5928`/`5935`「自身状态与目标减益状态」）与代码完全吻合，无需改字。
   - 装备卡同类计数对照（均与代码吻合，无需改字）：
     - 深渊武器录罪／灼瞳（`abyss_weapons.json`「1 种减益」）：`XTianqiAbyssWeapons.debuff_kinds(_logic, b)`（`modes/xiyou/core/tianqi_abyss_weapons.gd:720-730`），数 `b.state_ids`（`id != 1` 且 `XTianqiQiyinRule.debuff_state(id)` 或 `XBossStatus.panel_kind == "Debuff"`）＋ `b.buffs[i] < 0` 能力弱化。
     - 破阵武器千针匣（`breaker_weapons.json`「目标每有 1 种减益」）：`XTianqiBreaker._debuff_count(logic, b)`（`modes/xiyou/core/tianqi_breaker_weapons.gd:1506-1527`），数 `b.state_ids`（`id != 1` 且 `XTianqiQiyinRule.debuff_state(id)` 或灼烧／寄生／冻伤）＋ `b.buffs[i] < 0` 能力弱化 ＋ 破阵星痕／降抗 ＋ 七印「疫」。
     - 七印白印 4 件套（`qiyin_gear.json`「能力减益或七印减益（疫、降抗、少动）」）：`XTianqiQiyinEffects.debuff_count(logic, b)`（`modes/xiyou/core/tianqi_qiyin_effects.gd:1090-1099`），仅数 `b.buffs[i] < 0` 能力弱化 ＋ `plague`／`resist_down`／`lose_next` 三种七印减益（不数普通 `state_ids`）。

### 3. 等 T956／T957／T962 合了再扫清单（已避让，零撞行）

| 并发卡 | 正在改动的相关文件 | 避让说明与合后复扫事项 |
| --- | --- | --- |
| **T956** | `modes/xiyou/core/tianqi_secrets.gd`、`modes/xiyou/tianqi_data/general_books.json`、`modes/xiyou/ui/skin/skin_text.gd` | 本单未碰 `general_books.json` 与 `tianqi_secrets.gd`；待 T956 合入后重跑 `启封用词扫描.py` 检查新增秘籍说明 |
| **T957** | `modes/xiyou/core/tianqi_state_tip.gd`（L327+、`effect_text`、`popup_data`）、`modes/xiyou/core/tianqi_gear_card.gd`（L909、L1239-1264、L2680）、`skin_card.gd`、`skin_gear_detail.gd` | 本单仅改 `tianqi_state_tip.gd` L320/L509 与 `tianqi_gear_card.gd` L695/L1621，行段完全不重叠；待 T957 合入后检查状态弹窗对象化新文案及 `xiyou_t957_state_tip_target` 是否出现旧词 |
| **T962** | `modes/xiyou/tianqi_data/skill_rework.json`（L1494/2226/2232/2691/4934/5782）、`skill_categories.json`（L545）、`general_books.json`（L13959）、`tianqi_gear_book_fx.gd` | 本单 `skill_rework.json` 所改 42 行与 T962 零重叠；待 T962 合入后重跑 `启封用词扫描.py` 与 `导出技能面板.py --check` 复扫新增装备招式说明 |

### 4. `tests/` 旧词断言更新清单（v1.14，均改为新写法、未放宽兼容）

- `tests/xiyou_tianqi_affix_text.gd`（L143）：吸血详述改验每段 10% ＋ 单次施放合计 20%
- `tests/xiyou_tianqi_t908.gd`（L102）、`tests/xiyou_tianqi_t912.gd`（L445）：`5691 穹极` 改验 `净化自身减益`
- `tests/xiyou_tianqi_skill_category.gd`（L1156、L1449-1522）：`1374 阴五雷蚀` 弹窗净化断言改调 `XTianqiElementEffects.cleanseable_debuff(1374)`（实得「可净化」）；启封 `state_kind` 改验 `减益` 与常驻负面归 `常驻`＋负面色 `COL_DEBUFF`
- `tests/xiyou_tianqi_t566.gd`（L83-94）：启封页签改验 `减益`／常驻负面归 `常驻`（西游档 `xy_kinds` 保持不动）
- `tests/xiyou_tianqi_gear_card.gd`（L607）：名刀 饮血改验 450% ＋ `单次施放至多回复最大生命的 20%`
- `tests/xiyou_tianqi_t778_suit_signatures.gd`（L588）：`#181 九天玄女` 详情行断言同步为新空格与新词 `["治疗量 +10%", "净化目标 1 个减益", "暴击率 +8%"]` 并禁 `"驱散目标"`

### 5. 测试、静态校验与双端截图

- 静态与工具：`启封用词扫描.py`（命中 6 处、未豁免 0、豁免 6、问题 0）、`测试启封用词扫描.py`（5/5）、`测试工具回归.py`（6/6）、`测试选测.py CheckerTests CheckerStubParseTests`（32/32）、`发行空壳.py check`（163 脚本 1774 函数 0 缺）、`语法检查.py`（1788 `.gd` 0 问题）、`天启篇数据校验.py`（全绿）、`导出技能面板.py --check`（0 违规）。
- 本机专项与直接相关（单 Godot 串行；标★为返修 1 重跑）：
  - ★`xiyou_t955_debuff_terms`：39/39（含先红后绿 18 例外写死名单＋46 套装净化逐个真调 `cleanse_one_debuff`）
  - ★`xiyou_tianqi_t566`：20/20
  - ★`xiyou_tianqi_skill_category`：77/77
  - ★`xiyou_tianqi_t778_suit_signatures`：31/31（含 `#181 九天玄女` 套装与详情探针）
  - ★`xiyou_party_status_panel`（西游档零差异）：19/19
  - `xiyou_tianqi_affix_text`：39/39（初审）
  - `xiyou_tianqi_t908`：29/29（初审）
  - `xiyou_tianqi_t912`：119/119（初审）
  - `xiyou_tianqi_gear_card`：138/138（初审）
  - `xiyou_ui_skin_hud`（西游档零差异）：112/112（初审）
  - `xiyou_boss_status`（西游档零差异）：57/57（初审）
- 云端选测：没跑云端（按派单「只跑专项和直接相关几场，不推云端」与公共规矩 v1.13，留给合批）。
- 实机状态页截图（已检视，页签「减益 4 / 增益 1 / 常驻 2 / 全部 7」清晰，常驻负面「头封印」「不详」归常驻页签且保留红橙负面色与「常驻 · 不可净化」）：
  - 电脑（1280×720）：`00_项目管理/交付截图/luiluu_t955/pc_status_1280x720.jpg`
  - 手机（1600×720）：`00_项目管理/交付截图/luiluu_t955/mobile_status_1600x720.jpg`

## 本分支提交

- 见 `git log main..HEAD`（并入 `batch/qifeng-1226g` `da062f077` 后落表 T955）
