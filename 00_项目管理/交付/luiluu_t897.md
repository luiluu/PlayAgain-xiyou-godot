# 交付：luiluu/t897

- 车道／工作者：小A（gemini-4-neon-high，T897 治疗、复活、辅助也分凡技、玄技、天技）
- 状态：可合并

## 变更记录草稿

## 2026-12-24 【小A·未经审查】T897 治疗、复活、辅助纳入凡玄天两轴体系与全库战斗判类对齐（dev.待定）

- 玩家可见：启封模式下治疗、复活、辅助技能现在同样按消耗与冷却归入凡技、玄技、天技（与伤害招统一），说明标签写为「档次 · 用途 · 范围」（如「玄技 · 治疗 · 全体队友」），伤害招保持不写用途；带「卓越」符文之语的角色施放治疗／复活／辅助天技后同样触发 3 回合「余威」伤害 +10%；极限「下次凡技或普攻伤害 +40%」仅对伤害招生效，放治疗／辅助凡技时不生效也不消耗；西游档逐位不变。
- 双轴数据与查询／筛选接口（`modes/xiyou/tianqi_data/skill_categories.json`、`modes/xiyou/core/tianqi_skill_category.gd`）：升级为「档次（`basic`/`fanji`/`xuanji`/`tianji`）×用途（`damage`/`heal`/`revive`/`support`）」两根轴；严格按现有消耗／冷却／每场一次规矩完成 158 组非伤害招（179 号）与 52 个表外非伤害主动招分档，未私自开特例；新增 `tier_of`、`role_of`、`tier_of_actor_id`、`role_of_actor_id` 及给 T893 面板用的筛选接口 `available_tiers`、`available_roles`、`filter_by_tier`、`filter_by_role`、`filter_skills`；更新 `tag_parts` 双轴标签与 `build_skill_card` 用途判公式标题；保留旧 `category_of`/`order` 委托兼容未动之 `ui/`。
- 全库战斗判类统一（`core/tianqi_runewords.gd`、`core/tianqi_runeword_sigs.gd`、`core/tianqi_skill_peak.gd`、`core/tianqi_suits.gd`、`core/tianqi_orb_sets.gd`）：符文之语伤害数段（`normal`/`ult`）限定 `role == "damage"`（带少量伤害的辅助招不吃凡／玄／天伤害数段），治疗判类改问 `role_of == "heal"`；新增 `XTianqiRunewords.matches_cast_tier` 供「施放天技后」而不提伤害的卓越·余威（`afterglow`）使用，治疗／复活／辅助天技同样触发；`XTianqiSkillPeak` 极限余势 `_takes_carry` 限定普攻或伤害凡技，13 级极限效果仍按用途走，治疗／复活／辅助判断改问用途 `role_of`。
- 数据校验与专项测试（`03_转换工具/天启篇数据校验.py`、`03_转换工具/测试天启篇数据校验.py`、`tests/xiyou_tianqi_skill_category.gd`）：数据校验新增「每个主动招必须同时有合法档次与用途」规则（覆盖 155 人归并表＋284 表外主动招），全量校验与 265 个单测通过；指定 6 场 Godot 专项合计 383/383 全过。

## 交接板

- 下一步：
  - T893 车道合入本分支（阶段一头 `f148a65b8` 或本分支交付头）后，将 `ui/` 下 7 个文件切换至 `tier_of`/`role_of`/`available_tiers`/`available_roles`/`filter_skills`。
  - 审阅下方「规矩分出来明显不像的名单」，决定是否由 Kyo 拍板为其中部分技能单开特例。
- 用户试玩说明：启封模式下治疗、复活、辅助招已全部归入凡技、玄技、天技，标签明确标出「档次 · 用途 · 范围」，战斗判类与界面档次完全统一；西游档零改动。
- 需要用户决定：下方「规矩分出来明显不像的名单」中，是否需要为单复活（3 回合 30% MP）、5 回合低魔耗冷却招（7 招）或 0 冷却变身／重自伤辅助招单独开特例（本单严格按口径未私自开特例）。

## 进度账

- T897 治疗／复活／辅助纳入凡玄天双轴系统：0% → 100%，依据：158 组非伤害招＋284 表外主动招双轴数据落地、查询与 T893 筛选接口完工、全库非 UI 战斗判类逐处对齐、数据校验与 6 场指定专项 383/383 全过、西游档零改动。

## 可优化（流程／工具／效率）

- 无

## 一、158 组非伤害招与表外主动招分档汇总

严格沿用 `skill_categories.json` 现有规矩（TP≤35／冷却≤2／魔耗≤10% 归凡技；TP 40～65／冷却 3～4／魔耗 11%～19% 归玄技；TP≥80／冷却≥6／魔耗≥20% 或冷却 5 且魔耗≥20% 归天技；两样取高；每场一次归天技；内部变招继承入口主招），未开任何私自特例：

| 归属 | 用途 | 总组数（总号数） | 凡技 | 玄技 | 天技 |
| --- | --- | --- | --- | --- | --- |
| `skill_groups.json` | 治疗（含 67 混装组 2384/2385） | 35 组（44 号） | 24 组（33 号） | 7 组（7 号） | 4 组（4 号） |
| `skill_groups.json` | 复活 | 25 组（25 号） | 0 组（0 号） | 0 组（0 号） | 25 组（25 号） |
| `skill_groups.json` | 辅助（功能） | 98 组（110 号） | 21 组（26 号） | 34 组（39 号） | 43 组（45 号） |
| `extra_skills` 表外非伤害 | 治疗／复活／辅助 | 52 号 | 32 号（治4 辅28） | 12 号（治4 辅8） | 8 号（复3 辅5） |

说明：代码定义动态消耗／冷却的技能已按实机代码取真值：芙空 `11503`/`11509`（10% MP, cd=3 → 玄技）、`11521 共生吸气`（20% MP, cd=5 → 天技）；咩咩子 `11533`/`11542`（10% MP, cd=5 → 玄技）；谷雨 `10288`/`10290`/`10291`（2%～6% MP, cd=0 → 凡技）、`10289 请与我共赴花期`（5% MP, 天启 cd=3 → 玄技）；朵莉亚 `8153 逐浪·再释放`（`8152 逐浪` 内部触发壳号，按边界规则继承入口主招 `tianji`）。

## 二、规矩分出来明显不像的名单与理由（未私自开特例，供拍板）

| 类别 | 技能号与归属 | 现按规矩归档 | 为什么显得不太像／供参考理由 |
| --- | --- | --- | --- |
| 单体复活与全体复活同档 | 17 个单体复活（如 2 绿司机 `313 气死回生`、16 克莱德 `4549 次级复活术`、31 露茜 `622 复苏之歌` 等）＋ 3 个表外复活（`499`、`6240`、`7165`） | 天技（28 个复活全天技） | 单体复活冷却仅 3 回合，因魔耗统一 30%（≥20% 线）而全部归天技，与每场限 1 次的群体复活（如 `825 生命赞歌`、`5512 仪式:苏生`、`5573 混元渡厄`）同档；若希望区分单／群复活可考虑单复活改玄技，若认可复活本身战略权重极高则维持全天技。 |
| 冷却 5 回合且魔耗 <20%（7 招） | 39 沙和尚 `1112 流沙护体`（cd=5, 10% MP）、43 露丝 `1179 紫罗兰能量`（cd=5, 0 MP）、182 咩咩子 `11533 噬龙咆哮` / `11542 棘王咆哮`（cd=5, 10% MP）、通用书 `2824 光明护盾` / `5545 免疫转换` / `6624 龙舞天下[抽奖版]`（cd=5, 15% MP） | 玄技 | 处于 cd=5 空档（原规矩 3～4 玄技、6+ 或 5+20% MP 天技）；其中 `1179` 带下回合再动+回 50 TP、`11533/11542` 带自动解控+满棘刺+立刻再动，体量偏大招感，但是否上调天技需口径统一。 |
| 0 冷却整场变身／形态切换／核心强辅助（归凡技） | 164 贝吉特 `9943 界王拳`、`10562 五十倍界王拳`、`10563～10566 超级贝吉特 1/2/3/蓝`（超蓝战后自倒）；123 南宫恨 `6037 怒马凌关`（耗 24% 生命）；108 奈叶 `5692 小魔炮`（弹出魔炮六选一入口）及表外 `5689 凤霞·解放`、`5694 星煌`；85 爱莉表外 `7306/7307`（旧 500 MP 无冷却）、`7315 水晶结界`；75 智甚 `2682 灵光悟`（0 耗回 50 TP）；91 鼬 `7480 亲朋好友`（0 耗全队全属性+5%）；175 谷雨 `10291 此间尚有花荫`（3% MP 全队厚盾） | 凡技 | 均无 TP、无冷却、无 ≥11% 百分比魔耗，按纯数值规矩归凡技；但贝吉特超蓝变身（带战后倒地代价）、怒马凌关（24% HP 代价）、小魔炮（实际引导大炮）体感更像玄技或天技。 |
| 3 回合高蓝耗单人治疗归天技 | 180 五条悟 `10637 反转术式`（cd=3, 30% MP） | 天技 | 因魔耗 30%（≥20%）归天技；与另外 3 个 6 回合全体大奶（`8038 神爱世人`、`5571 黄庭圣经`、`6274 白昼·精灵神祝`）同档，且五条悟带「卓越」符文时放反转术式可触发 3 回合余威 +10% 伤害。 |
| 不占行动的每场一次技能 | 71 诸葛孔明 `10755 五行移位`（0 耗, cd=99, `free_action=true`） | 天技 | 按「每场一次归天技」归天技；若诸葛孔明带「卓越」符文，不占行动切换五行即可触发 3 回合余威 +10% 伤害（每场仅限 1 次，无循环）。 |
| 非战斗菜单技能（`occasion == 2`） | 147 天剑非天 `10494 剑道争锋（胜）`、164 贝吉特 `9946 极意功`、71 诸葛孔明表外 `2525/2526/2527`、通用 `10455 专武·特效吸取` | 凡技 | 仅在菜单使用、无战斗消耗冷却，按规矩归凡技。 |

## 三、全库逐处改清单（含留给 T893 的 `ui/` 清单）

### 已改（`core/`、`tianqi_data/`、`03_转换工具/`、`tests/`）

1. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/skill_categories.json`：改为 `tier_order`/`role_order`/`tiers`/`roles`/`internal_tier_map`/`internal_role_map`/`non_damage_tiers`（179 号）与双轴 `extra_skills`（284 号）。
2. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_skill_category.gd`：
   - 新增 `tier_order`/`role_order`/`tier_key_of`/`role_key_of`/`tier_meta`/`role_meta`/`tier_name`/`role_name`/`tier_of`/`role_of`/`tier_of_actor_id`/`role_of_actor_id`；
   - 新增 T893 筛选接口 `available_tiers`/`available_roles`/`filter_by_tier`/`filter_by_role`/`filter_skills`；
   - 更新 `tag_parts`（非伤害招输出「档次 · 用途 · 范围」，伤害招不写用途）；
   - `build_skill_card` 公式栏名目由问 `key` 改问 `role`；
   - `draw_badge` 补 `blade` 角标（供 `damage` 用途筛选）；
   - `order`/`category_of`/`category_of_actor_id` 保留兼容委托至档次。
3. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_runewords.gd`：
   - `matches_skill("normal"|"ult")` 改问 `tier_of` 且限定 `role_of == "damage"`（伤害数段不误加到带少量伤害的辅助招）；
   - `matches_skill("basic")` 改问 `tier_of == "basic"`；
   - `matches_skill("heal")` 改问 `role_of == "heal"`；
   - 新增 `matches_cast_tier(tier_key, item, actor)`：按档次判（不限用途），供「施放玄技／天技后」不提伤害的效果调用。
4. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_runeword_sigs.gd`：
   - `end_action` 中 #27 卓越·余威（`afterglow`）改为调用 `XTianqiRunewords.matches_cast_tier("tianji", skill, u)`；
   - `_is_heal_hit`／`_is_heal_or_buff` 透传施放者 `u` 给 `XTianqiRunewords.matches_skill("heal", skill, actor)`。
5. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_skill_peak.gd`：
   - `_takes_carry` 改问 `tier_of == "basic"` 或 `tier_of == "fanji" and role_of == "damage"`（治疗凡技／辅助凡技不生效也不消耗余势）；
   - 新增 `_is_grouped_role` 在启封下改问 `role_of` 并守住归并表门控（防表外 0 耗切形态招误触无耗回 TP），`effect_kind`/`end`/`heal_mult`/`revive_add`/`overheal`/`cost_rate`/`top_saving` 全部改问用途。
6. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_suits.gd`：`_is_heal_skill` 透传施放者 `u` 给 `XTianqiRunewords.matches_skill("heal", skill, actor)`（走 `role_of == "heal"`）。
7. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_orb_sets.gd`：`_is_nature_or_heal` 透传 `u` 给 `XTianqiRunewords.matches_skill("heal", skill, u)`（走 `role_of == "heal"`）。
8. `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 与 `测试天启篇数据校验.py`：升级 `skill_categories_rules` 强校验每个主动招必须有合法档次和合法用途。
9. `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_skill_category.gd`：补齐双轴、筛选接口、战斗判类（余势不吃治疗／辅助凡技、13 级按用途、带伤辅助不吃伤害符文、非伤害天技触发卓越余威）与西游隔离断言。

### 留给 T893 车道改的 `ui/` 调用处（本单按派单未动 `ui/`）

1. `modes/xiyou/ui/skill_scene.gd:122`：当前用 `category_of` 按单键筛 → T893 接 `filter_skills(a, out, tier_filter, role_filter)`。
2. `modes/xiyou/ui/skin/skin_skill_page.gd:237,488,494`：列表角标与筛选条 → T893 接 `tier_of`／`role_of` 与 `available_tiers`／`available_roles`。
3. `modes/xiyou/ui/skin/skin_battle.gd:73`：战斗选招角标 → `tier_of`（目前通过 `category_of` 兼容已自动读档次）。
4. `modes/xiyou/ui/forget_skill_scene.gd:256`：遗忘页角标 → `tier_of`（目前兼容已自动读档次）。
5. `modes/xiyou/ui/skin/skin_book_page.gd:463,480`：图鉴技能标签 → `tier_of_actor_id`／`role_of_actor_id`（目前兼容已自动读档次）。
6. `modes/xiyou/ui/skin/skin_card.gd`／`help_card.gd`：已自动通过 `tag_parts` 显示「玄技 · 治疗 · 全体」并保留档次角标与双轴 tip。

## 四、因此变强或变弱的效果逐条清单与循环核查（第 5 条）

- **无限循环／免费再动核查结论**：**无任何无限循环、无任何免费再动**。全库冷却缩减、再动（`action_plus_set`／`queue_again`／`free_action`）、再释放（`recast`／`again_use`）均不以凡／玄／天技档次作为触发条件；`XTianqiSkillPeak.end` 的无耗功能招回 TP 仍限定在 `skill_groups` 内且 `_free` 已明确排除 `free_action`。
- **变强（1 项）**：
  - **符文之语 #27 卓越·余威（`afterglow`，`core/tianqi_runeword_sigs.gd:920`）**：效果为「施放天技后 3 回合自身伤害 +10%（全伤池，刷新不叠）」，不提伤害。现在施放**治疗天技**（4 号：小明 `8038`、云霄 `5571`、伊莉雅 `6274`、五条悟 `10637`）、**复活天技**（25 组＋表外 3 号）、**辅助天技**（43 组 45 号＋表外 5 号，如冷血、武神斗气、佛陀真身、激励之歌、酒神、七星续命、武魂真身、阴阳合一、王鳞龙心、渡鸦神话封解、芙空共生吸气、诸葛五行移位）后也会触发 3 回合全伤池 +10%。刷新不叠、不减冷却、不给再动，无循环风险。
- **变弱**：**无**。
- **核对后保持不变的其余系统**：
  - **符文之语数段（2K）**：`normal`（十字军／祭礼）、`ult`（强能／卓越）、`basic`（曜日／怒击／破晓）均限定 `role == "damage"`，带少量伤害的辅助招（`5613`、`6034`、`6035` 等）不吃伤害数段；`heal`（喜悦之舞／天使庇护／治疗之神）改问 `role_of == "heal"`，行为不变；其余 35 条符文招牌不看凡玄天档次。
  - **技能 11～13 级与极限（`XTianqiSkillPeak`）**：余势只由伤害玄／天技产出、只由普攻／伤害凡技吃并消耗；治疗／辅助／复活 13 级极限仍按用途走（盈护／绵长·冷却·省耗／照旧）；省消耗改问用途 `role_of`，行为不变。
  - **词条（随机词条／技能等级词条／弱者词条／异化词条）**：`XTianqiSkillAffix` 权重仍读 `skill_groups.json` 内部 `type` 与 `affix_table.json` 的 `main_types`，权重不变；再释放 `can_recast_skill` 不看凡玄天档次。
  - **道法／套装／宝珠套装／七印／烙印／浸染／秘籍**：九天玄女 5 件（`tianqi_suits.gd`）与春生宝珠（`tianqi_orb_sets.gd`）通过 `matches_skill("heal")` 改问用途，行为不变；七印、烙印、浸染、秘籍无按凡玄天档次触发的机制。
  - **专武（破印兵器／专武重做）**：清净杖（`support_mp_refund`）按 `not is_atk and not is_guard and not is_dmg` 判非伤害技能返 12% MP，行为不变；其余破印兵器与专武重做不看凡玄天档次。
  - **状态与角色专属模块**：全库状态与专属角色机制均按具体技能号或伤害类型判定，不受档次轴影响。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiSkillCategory.order` / `category_of` / `category_of_actor_id` / `key_of` / `meta` / `display_name` / `shows_damage_tags` | 调用方 749 处逐处核（`git grep -nE '[^[:alnum:]_](order|category_of|category_of_actor_id|key_of|meta|display_name|shows_damage_tags)[[:space:]]*\(' -- '*.gd'`；其中 `XTianqiSkillCategory.` 实际调用 24 处，其余为各角色／皮肤同名函数） | `order`/`category_of`/`category_of_actor_id` 兼容委托至档次轴，未动之 `ui/`（`skill_scene`/`skin_skill_page`/`skin_battle`/`forget_skill_scene`/`skin_book_page`）全部安全无报错且即时展示档次；`key_of`/`meta`/`display_name` 同时认四档、四用途与全部内部键；`shows_damage_tags` 仅本类 `tag_parts` 调用，已切用途 `damage`。 |
| `XTianqiSkillCategory.tag_parts` / `build_skill_card` | 调用方 18 处逐处核（`git grep -nE '[^[:alnum:]_](tag_parts|build_skill_card)[[:space:]]*\(' -- '*.gd'`） | `tag_parts` 保留全部旧键（`key`/`name`/`color`/`badge`/`tip`/`scope`/`damage_type`/`element`/`parts`/`line`）并新增双轴键（`tier`/`role` 等），伤害招标签不变、非伤害招输出「档次 · 用途 · 范围」；`build_skill_card` 改问 `role` 决定公式名目「治疗／复活／伤害」；西游档受 `on()` 守卫零改动。 |
| `XTianqiRunewords.matches_skill` | 调用方 42 处逐处核（`git grep -nE '[^[:alnum:]_]matches_skill[[:space:]]*\(' -- '*.gd'`） | 生产调用方共 4 处（`tianqi_runewords.gd` 3 处、`tianqi_runeword_sigs.gd` 4 处、`tianqi_suits.gd` 1 处、`tianqi_orb_sets.gd` 1 处，其余为测试）：`normal`/`ult` 伤害数段限定 `role == "damage"` 防止带伤辅助招误增伤；`heal` 改问用途 `role_of == "heal"`；卓越·余威改走新增 `matches_cast_tier("tianji")`；西游档走旧分支零改动。 |
| `XTianqiSkillPeak.effect_kind` / `heal_mult` / `revive_add` / `overheal` / `cost_rate` / `top_saving` | 调用方 53 处逐处核（`git grep -nE '[^[:alnum:]_](effect_kind|heal_mult|revive_add|overheal|cost_rate|top_saving)[[:space:]]*\(' -- '*.gd'`） | `_takes_carry` 限定普攻或伤害凡技（放治疗／辅助凡技不吃不消耗余势）；治疗／复活／辅助判定在启封下通过 `_is_grouped_role` 改问 `role_of` 并守住归并表范围，13 级极限仍按用途走，省耗逻辑与西游档隔离全部经 `xiyou_tianqi_skill_peak` 97/97 与 `xiyou_tianqi_skill_category` 39/39 验证。 |

## 测试与验证

- **没跑云端**：按派单「测试用 并行测试.py --jobs 1，跑 category、skill_level、skill_affix、skill_peak、runewords、runeword_sigs；整套归合批」，本分支未推云端选测与全量回归。
- **静态校验**：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `python3 03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py`：265/265 通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：通过（退出码 0；顺手补齐底座 `b1924bc4e` 的 `XTianqiSkillCategory.actual_scope` 顶层发行值 `"0"` 与 `XTianqiSkillPeak.state_level` 空值安全登记）
- **本机 6 场指定 Godot 专项**（`并行测试.py --jobs 1`）：
  - `xiyou_tianqi_skill_category.tscn`：39/39
  - `xiyou_tianqi_skill_level.tscn`：57/57
  - `xiyou_tianqi_skill_affix.tscn`：96/96
  - `xiyou_tianqi_skill_peak.tscn`：97/97
  - `xiyou_tianqi_runewords.tscn`：46/46
  - `xiyou_tianqi_runeword_sigs.tscn`：48/48

## 本分支提交

- `f148a65b8` T897: 治疗复活辅助双轴分档数据、XTianqiSkillCategory 查询与筛选接口及校验（阶段一头，供 T893 合并）
- `5469ec3b5` T897: 全库战斗判类改问双轴（档次×用途）并补齐专项测试
- `f31082f31` T897: 添加交付单 luiluu_t897.md
