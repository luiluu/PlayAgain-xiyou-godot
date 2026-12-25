# 交付：luiluu/t897

- 车道／工作者：小A（gemini-4-neon-high，T897 治疗、复活、辅助也分凡技、玄技、天技＋二轮两条通用规矩＋T893 复核并入五处判定）
- 状态：可合并

## 变更记录草稿

## 2026-12-24 【小A·未经审查】T897 治疗、复活、辅助纳入凡玄天两轴体系、两条通用规矩与五处战斗判定对齐（dev.待定）

- 玩家可见：启封模式下治疗、复活、辅助技能现在同样按消耗与冷却归入凡技、玄技、天技（与伤害招统一），说明标签写为「档次 · 用途 · 范围」（如「玄技 · 治疗 · 全体队友」），伤害招保持不写用途且删去冗余伤害提示；扣自身生命比例套魔耗线（≥20% 归天技、11%～19% 归玄技）与放完／战后倒地归天技，怒马凌关、超蓝变身、随性伴音、坠机、丢你蕾姆、搏命 IV/V 照此归天技；带「卓越」符文之语的角色施放占行动的治疗／复活／辅助天技后同样触发 3 回合「余威」伤害 +10%，不占行动的招（诸葛孔明五行移位）不算「施放天技后」不触发余威；极限「下次凡技或普攻伤害 +40%」仅对伤害招生效，放治疗／辅助凡技时不生效也不消耗；神魔不许·恨锁天地按每场一次归天技；书技追加（斩天拔剑术·再释放、冥花葬*乱心／彼岸）与角色追加一致不吃凡／玄符文与极限余势；符文「单体」「全体」加成改按实际打到范围（`actual_scope`）算并与标签一致；兼作替换普攻与书技的 6 招（3897～3900、6170、6181）当书技主动放按消耗分档、作替换普攻仍算普攻；带伤害的复活／辅助招（7303、6034、6035、5613、5514）严格按用途算不吃任何伤害加成；西游档逐位不变。
- 双轴数据、归并生成与查询接口（`modes/xiyou/tianqi_data/skill_categories.json`、`modes/xiyou/tianqi_data/skill_groups.json`、`modes/xiyou/core/tianqi_skill_category.gd`、`03_转换工具/天启篇技能归并生成.py`、`03_转换工具/天启篇技能归并_例外.json`）：升级为「档次（`basic`/`fanji`/`xuanji`/`tianji`）×用途（`damage`/`heal`/`revive`/`support`）」两根轴；补齐两条通用规矩（扣血比例套魔耗线＋自倒归天技；不占行动不算施放天技后），删除 `roles.damage.tip`；修正 `天启篇技能归并生成.py` 将 `终式` 误列 `SUB_PREFIX` 且未将 `终式`／`cooldown>=99` 伤害招归 `大招` 的根因（6039 归 `大招` 并去掉误标 `sub`/`only_sub`，5757/5763 登记 `改型` 并重生成 `skill_groups.json` 与 `分类表.md`）；`skill_categories.json` 新增 `followup_sub_ids`（2827、6230、6231）与 `dual_attack_book_tiers`（3897～3900、6170、6181）；`XTianqiSkillCategory` 新增 `TIER_ORDER`/`ROLE_ORDER` 常量、双轴查询与 T893 筛选接口，并让 `is_followup_sub` 识别书技追加、`tier_of` 对 6 招双栖招区分替换普攻与书技主动放。
- 全库战斗判类统一（`core/tianqi_runewords.gd`、`core/tianqi_runeword_sigs.gd`、`core/tianqi_skill_peak.gd`、`core/tianqi_suits.gd`、`core/tianqi_orb_sets.gd`）：符文之语伤害数段（`normal`/`ult`/`single`/`aoe`）统一限定 `role == "damage"`（堵住 6034/6035/5613/5514 漏吃单体符文与 7303 误吃伤害加成），`single`/`aoe` 改走 `XTianqiSkillCategory.actual_scope(item, actor)`（保留 `kd` 含全体／随机兜底使 2358/2377 不跌回单体），`tianqi_runeword_sigs.gd` #5 泥泞透传施放者 `u`；`matches_cast_tier` 排除 `free_action: true`（10755 五行移位不触发卓越余威）；`XTianqiSkillPeak._takes_carry` 排除 `is_followup_sub` 并限定普攻或伤害凡技，13 级极限效果仍按用途走。
- 数据校验与专项测试（`03_转换工具/天启篇数据校验.py`、`03_转换工具/测试天启篇数据校验.py`、`tests/xiyou_tianqi_skill_category.gd`）：强校验两轴齐全、`roles.damage.tip == ""`、`followup_sub_ids`、`dual_attack_book_tiers` 与两条新边界规则；补齐二轮通用规矩与五处判定全部断言，合入 `luiluu/t893` 头 `18d759123` 且未改动任何 `ui/` 文件。

## 交接板

- 下一步：
  - 本分支已合入 `luiluu/t893`（`18d759123`）且未动 `ui/`，请 cc 核查后合批；
  - 将下方「五、P2-4 符文单体／全体改按 `actual_scope` 逐招涨跌表」交 T890 数值侧备查。
- 用户试玩说明：启封模式下治疗、复活、辅助招已全部归入凡技、玄技、天技，扣血／自倒规矩、不占行动不触余威、神魔不许天技、书技追加、实际范围符文、双栖普攻书技分离与带伤非伤害招用途护栏均已对齐实机；西游档零改动。
- 需要用户决定：无（一轮名单已由 Kyo／协调拍板定两条通用规矩，本轮全部落地）。

## 进度账

- T897 治疗／复活／辅助纳入凡玄天双轴系统＋二轮通用规矩＋T893 复核五处战斗判定：0% → 100%，依据：两轴数据与归并生成修复落地、两条通用规矩与五处战斗判定全部合入并补齐校验／专项断言、`ui/` 零改动、西游档零改动。

## 可优化（流程／工具／效率）

- 无

## 一、158 组非伤害招、表外主动招与两条通用规矩分档汇总

沿用 `skill_categories.json` 消耗／冷却／每场一次规矩，加上二轮补入的两条通用规矩（① 扣自身生命比例套魔耗线：≤10% 凡技、11%～19% 玄技、≥20% 天技，放完自己倒下／战后倒地归天技；② 不占行动 `free_action: true` 不算「施放玄技／天技后」）：

| 归属 | 用途 | 总组数（总号数） | 凡技 | 玄技 | 天技 |
| --- | --- | --- | --- | --- | --- |
| `skill_groups.json` | 治疗（含 67 混装组 2384/2385） | 35 组（44 号） | 24 组（33 号） | 7 组（7 号） | 4 组（4 号） |
| `skill_groups.json` | 复活 | 25 组（25 号） | 0 组（0 号） | 0 组（0 号） | 25 组（25 号） |
| `skill_groups.json` | 辅助（功能） | 98 组（110 号） | 20 组（24 号） | 33 组（38 号） | 45 组（48 号） |
| `extra_skills` 表外非伤害 | 治疗／复活／辅助 | 52 号 | 32 号（治4 辅28） | 12 号（治4 辅8） | 8 号（复3 辅5） |

### 规矩 1（扣血套魔耗线＋自倒归天技）全库扫描与改动名单（共 7 招：非伤害 3 招＋伤害 4 招，伤害招 ≤10 已一并改）

| 归属 | 技能号与名 | 改动 | 依据 |
| --- | --- | --- | --- |
| 非伤害（辅助） | 123 南宫恨 `6037 怒马凌关` | 凡技 → 天技 | 启封实耗 20% HP（≥20% 线） |
| 非伤害（辅助） | 129 长崎爽世 `5637 随性伴音` | 玄技 → 天技 | 启封实耗 30% HP（≥20% 线） |
| 非伤害（辅助） | 164 贝吉特 `10566 超级贝吉特蓝` | 凡技 → 天技 | 战后自倒代价（自倒归天技；同组 10563～10565 仍凡技） |
| 伤害（归并表） | 109 牢大 `5763 坠机` | 玄技（爆发） → 天技（大招） | 启封实耗 20% HP（≥20% 线） |
| 伤害（归并表） | 115 蕾姆 `5757 丢你{115}` | 玄技（爆发） → 天技（大招） | 实耗 33% HP（≥20% 线） |
| 伤害（装备主动） | 装备 `3928 搏命IV` | 玄技 → 天技 | 实耗 20% HP（≥20% 线） |
| 伤害（装备主动） | 装备 `3929 搏命V` | 玄技 → 天技 | 实耗 33% HP（≥20% 线） |

- 核对未变档（排除误报）：`5633 即兴碎拨`（启封实耗 10% HP → 仍凡技）、`5635 独奏风暴`（10% HP＋耗光 TP → 仍玄技）、`10291 此间尚有花荫`（花谷雨生命储备非自扣 HP → 仍凡技）、`10006 爆裂火球`（趴下 1 回合非阵亡 → 仍玄技）、`11509`/`3927`（15% HP，本已玄技）、`2358`/`5434`/`7471`/`7481`/`7482`/`5761`/`10458`（本已天技，`2358` 已从 `exceptions` 移出改由通用规矩覆盖）。
- 规矩 2（不占行动不算施放天技后）全库扫描：仅 1 招 `free_action: true` —— 71 诸葛孔明 `10755 五行移位`（`matches_cast_tier` 显式拦下，不触发卓越·余威）。
- 删除冗余伤害提示：`roles.damage.tip` 清空为 `""`，数据校验与单测同步锁死。

## 二、T893 复核并入五处判定落地说明

1. **P2-2：`6039 神魔不许·恨锁天地` 归天技（含根因与同类全扫）**
   - **根因**：`skill_rework.json` 中 `6039` 为 `kind="终式全体"`、`cooldown=99`（每场一次），`03_转换工具/天启篇技能归并生成.py` 一方面把 `'终式'` 误写进了 `SUB_PREFIX`（导致 `6039` 被标为 `sub`/`only_sub`，连带 `is_followup_sub` 返 `true` 挡掉了符文 `ult`），另一方面 `type_of()` 只认 `大招*` 不认 `终式*` 与 `cooldown >= 99`，导致 `6039` 落成 `常规·全体`（凡技）。
   - **修法**：从 `SUB_PREFIX` 移除 `'终式'`，并在 `type_of()` 补上 `k.startswith('终式') or ((row.get('cooldown') or 0) >= 99 and row.get('damage'))` → `'大招'`；重跑 `天启篇技能归并生成.py` 并通过 `--check`。
   - **同类全扫**：全库扫描全部已分类主动招的 `cooldown >= 99`、`<Cooldown: 99>`、`每场一次` 文案及 `终式*` 类别，除 `6039` 外**无任何遗漏**（其余每场一次招均已为天技；另一招原 `终式` 9995 剑九已在 T644 改为 `kind="大招"`）。
2. **P2-3：书技追加 `2827`、`6230`、`6231` 纳入 `is_followup_sub`**
   - 全扫 `general_books.json` 确认仅此 3 招（`2827 斩天拔剑术·再释放`、`6230 冥花葬*乱心`、`6231 冥花葬*彼岸`）为触发追加副招。
   - 在 `skill_categories.json` 登记 `followup_sub_ids: [2827, 6230, 6231]`，`XTianqiSkillCategory.is_followup_sub()` 同步识别，不吃 `normal`/`ult` 符文且 `XTianqiSkillPeak._takes_carry()` 亦排除 `is_followup_sub`（不吃也不耗余势），与角色追加招一致。
3. **P2-4：符文「单体」「全体」改按 `actual_scope` 算**（逐招名单与涨跌见下方第五节，供 T890 备查）
   - `core/tianqi_runewords.gd` `matches_skill("aoe"|"single")` 启封下改读 `XTianqiSkillCategory.actual_scope(item, actor)` 且限定 `role == "damage"`（保留 `kd.contains("全体") or kd.contains("随机")` 兜底，使 2358 破血狂攻／2377 真气珠 20/30 级后条件全体不误退回单体）。
   - `core/tianqi_runeword_sigs.gd` #5 泥泞（`mire`）改为 `XTianqiRunewords.matches_skill("aoe", skill, u)` 透传施放者，使云裳云丝展幅等按角色动态变全体的技能同步生效。
4. **P3-1：`3897～3900`、`6170`、`6181` 书技主动放与替换普攻分离**
   - **可干净分开**：在 `skill_categories.json` 新增 `dual_attack_book_tiers`（`3897`/`3898`: `fanji` TP 15；`3899`/`3900`/`6170`: `xuanji` 10% MP＋CD 3；`6181`: `fanji` 0 耗无冷却）。`XTianqiSkillCategory.tier_of(actor, skill_id)` 优先判定：若 `actor is XActor` 且 `actor.attack_skill_id() == skill_id`（挂了对应 `<Replace Attack>` 被动如 3902～3906／6174／6183）则返回 `"basic"`；当书技主动放（未挂替换普攻被动）或图鉴无角色（`actor == null`）时按消耗返回 `fanji`/`xuanji`。
   - 边界说明：若同一角色同时学会某招书技且挂着它的 `<Replace Attack>` 被动，引擎底层 `XBattleLogic` / `XBattler.is_attack` 以技能号识别，此时该招本身就是该角色的当前普攻，统一按 `basic` 结算。
5. **带伤害的复活／辅助招（`7303`、`6034`、`6035` 及同类 `5613`、`5514`）按用途算，不吃伤害加成**
   - 原 `matches_skill("single")` 未判 `role == "damage"`，导致 `6034`、`6035`、`5613`、`5514` 漏吃单体伤害符文；现 `normal`/`ult`/`single`/`aoe` 四支均强制 `role == "damage"`，`7303`（复活）、`6034`/`6035`/`5613`/`5514`（辅助）全部不吃任何伤害符文、不吃也不耗余势、不拿 11～13 级伤害加成，已全部写进专项断言。

## 三、全库逐处改清单

1. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/skill_categories.json`：双轴数据、清空 `roles.damage.tip`、补两条通用规矩及 5 招归档上调、新增 `followup_sub_ids` 与 `dual_attack_book_tiers`。
2. `03_再刷重制_Godot/03_转换工具/天启篇技能归并生成.py`、`03_再刷重制_Godot/03_转换工具/天启篇技能归并_例外.json`、`03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/skill_groups.json`、`03_再刷重制_Godot/04_验证/T869_技能归并/分类表.md`：修正 `终式`／`cd>=99` 归 `大招`（6039）、登记 `5757`/`5763` 扣血 ≥20% 改 `大招` 并重生成归并表。
3. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_skill_category.gd`：双轴查询与 T893 筛选接口、补 `TIER_ORDER`/`ROLE_ORDER` 常量（对接 `18d759123` 的 `ui/` 调用而零改 `ui/`）、`is_followup_sub` 认书技追加、`tier_of` 分离 6 招双栖普攻／书技。
4. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_runewords.gd`：`normal`/`ult`/`single`/`aoe` 统一限定 `role == "damage"`、`single`/`aoe` 改走 `actual_scope`、`matches_cast_tier` 排除 `free_action`。
5. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_runeword_sigs.gd`：#27 卓越·余威走 `matches_cast_tier("tianji", skill, u)`、#5 泥泞透传 `u`、治疗判定透传施放者。
6. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_skill_peak.gd`：`_takes_carry` 排除 `is_followup_sub` 并限定普攻或伤害凡技，非伤害用途判断改走 `role_of`。
7. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_suits.gd`、`core/tianqi_orb_sets.gd`：治疗判定透传施放者改问用途。
8. `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`、`测试天启篇数据校验.py`、`tests/xiyou_tianqi_skill_category.gd`：校验与专项断言覆盖全部新增规则与五处判定。
9. `ui/`：相对 `luiluu/t893` 头 `18d759123` **零改动**。

## 四、因此变强或变弱的效果逐条清单与循环核查

- **无限循环／免费再动核查结论**：**无任何无限循环、无任何免费再动**。全库再动／冷却缩减／再释放均不以凡玄天档次为条件；诸葛 `10755 五行移位` 已按规矩 2 拦截，不触发余威。
- **变强**：
  1. **符文之语 #27 卓越·余威（`afterglow`）**：占行动的治疗天技（4 号）、复活天技（25 组＋表外 3 号）、辅助天技（45 组 48 号＋表外 5 号，含新上调的 `6037 怒马凌关`、`5637 随性伴音`、`10566 超蓝变身`，不含不占行动的 `10755 五行移位`）施放后均触发 3 回合全伤池 +10%（刷新不叠）。
  2. **扣血 ≥20% 的 4 招伤害招（`5763 坠机`、`5757 丢你蕾姆`、`3928 搏命IV`、`3929 搏命V`）与 `6039 神魔不许·恨锁天地`**：改归天技后，符文从凡／玄（T2 +8%／T3 +12%）切到天技（T2 强能 +15%／T3 卓越 +20%＋余威）；`6039` 去掉误标 `sub` 后同时恢复正常吃天技符文与 13 级余势产出。
  3. **3897～3900、6170、6181 当书技主动放时**：未挂替换普攻被动时从普攻（曜日 +8%／怒击 +12%／破晓 +18%）切回凡／玄技（十字军 +8%／祭礼 +12%），挂替换普攻被动时照旧走普攻不变。
- **变弱**：
  1. **书技追加 `2827`、`6230`、`6231`**（P2-3）：不再吃凡／玄符文（十字军 +8%／祭礼 +12%）与极限余势（+40%），与角色追加招拉齐。
  2. **带伤辅助招 `6034`、`6035`、`5613`、`5514`**（第 5 项）：堵住原 `matches_skill("single")` 漏口，不再吃单体符文（致密 +6%／破碎 +10%／修罗斩 +10%／冻血 +15%）。
  3. **P2-4 单体改全体 31 号＋云裳 4 号**：穿单体符文时失效、穿全体符文时生效，同档最优对口换装微降 1～3 百分点，详见下方第五节。

## 五、P2-4 符文单体／全体改按 `actual_scope` 逐招清单与涨跌（供 T890）

符文之语同档基准：单体＝T1 致密 **+6%**、T2 破碎／修罗斩 **+10%**、T3 冻血 **+15%**；全体＝T1 泥泞 **+5%**（另附全体敌敏捷 −8%／首领 −4%，2 回合）、T2 扉页 **+8%**、T3 战争呐喊 **+12%**。

- **单体 → 全体（常驻 10 组 31 号＋云裳动态 4 号）**：
  - 若原穿**全体符文**：**0% → +5%（T1，＋泥泞减速）／+8%（T2）／+12%（T3）**（净涨 +5%／+8%／+12%）；
  - 若原穿**单体符文**：**+6%／+10%／+15% → 0%**（净跌 **−5.66%／−9.09%／−13.04%**）；
  - 若按**同档最优对口换装**（单→群）：**T1 −0.94%（−1 百分点）、T2 −1.82%（−2 百分点）、T3 −2.61%（−3 百分点）**；
  - 若穿档次符文（强能／卓越／十字军／祭礼等）：**0% 变化**。

| 角色 | 技能号 | 技能名 | 档次 | 原判 → 新判 | 说明 |
| --- | --- | --- | --- | --- | --- |
| 2 绿司机 | 504、4755～4760（7 号） | 绿光普照（含神陨／魔灭／苍琉） | 玄技 | 单体 → 全体 | 序列 `action effect: enemies` |
| 7 茉蕾 | 3518、4774（2 号） | 一袋米扛几楼 | 天技 | 单体 → 全体 | 序列 `action effect: enemies` |
| 71 诸葛孔明 | 5163～5167（5 号） | 知天意·金／木／水／火／土 | 凡技（追加） | 单体 → 全体 | 序列 `action effect: enemies` |
| 78 十三娘 | 3737～3742（6 号） | 苍夜～苍夜MAX | 凡技 | 单体 → 全体 | 序列 `action effect: enemies` |
| 80 白起 | 4449（1 号） | 夜幕凉 | 凡技 | 单体 → 全体 | 序列 `action effect: enemies` |
| 81 申公豹 | 4833（1 号） | 口含先天~! | 凡技（追加） | 单体 → 全体 | 序列 `action effect: enemies` |
| 84 小毒 | 5540（1 号） | DEBUFF之斩 | 凡技（追加） | 单体 → 全体 | 序列 `action effect: enemies` |
| 88 西西卡 | 5918（1 号） | 知天意释放 复制版 | 凡技（追加） | 单体 → 全体 | 序列 `action effect: enemies` |
| 94 命运编织者 | 6862～6867（6 号） | 命运·天降之火／骇人之风／大地律动／灭世雷霆／冰河世纪／混沌重铸 | 凡技 | 单体 → 全体 | 序列 `action effect: enemies` |
| 154 夏娜 | 10015（1 号） | 零时迷子 | 玄技 | 单体 → 全体 | 序列 `action effect: enemies` |
| 174 云裳 | 10270、10271、10274、10282（4 号） | 云丝展幅覆盖四招（动态） | 凡／玄／天 | 单体 → 全体（习得 10276 达阶后） | 未达阶仍单体；泥泞已同步透传 `u` |

- **带伤非伤害招由单体 → 无（4 号，第 5 项纠偏）**：72 阿语 `5514 仪式:长梦`、119 千早爱音 `5613 社交交涉`、123 南宫恨·武道 `6034 绵指扣穴`、`6035 离魂术`（穿单体符文时 +6%/+10%/+15% → 0%，净跌 −5.66%/−9.09%/−13.04%）。
- **保持全体不变**：64 杰诺 `2358 破血狂攻`、67 科妮莉亚 `2377 真气珠`（条件升级全体，`kd` 带「全体」兜底保留全体不变）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiSkillCategory.order` / `category_of` / `category_of_actor_id` / `key_of` / `meta` / `display_name` / `shows_damage_tags` | 调用方 758 处逐处核（`git grep -nE '[^[:alnum:]_](order\|category_of\|category_of_actor_id\|key_of\|meta\|display_name\|shows_damage_tags)[[:space:]]*\(' -- '*.gd'`） | 兼容委托至档次轴；新增 `TIER_ORDER`/`ROLE_ORDER` 常量对接 `18d759123` 的 `ui/` 调用，零改 `ui/`；`key_of`/`meta`/`display_name` 覆盖四档、四用途与内部键。 |
| `XTianqiSkillCategory.tier_of` / `role_of` / `is_followup_sub` | 调用方 212 处逐处核（`tier_of` 157、`role_of` 47、`is_followup_sub` 8，`git grep -nE '[^[:alnum:]_](tier_of\|role_of\|is_followup_sub)[[:space:]]*\(' -- '*.gd'`） | `tier_of` 对 6 招双栖招按 `attack_skill_id()` 分离替换普攻与书技主动放；`is_followup_sub` 增认 `followup_sub_ids`（2827、6230、6231）；西游档受 `on()` 守卫零改动。 |
| `XTianqiSkillCategory.tag_parts` / `build_skill_card` | 调用方 18 处逐处核（`git grep -nE '[^[:alnum:]_](tag_parts\|build_skill_card)[[:space:]]*\(' -- '*.gd'`） | 保留旧键并输出双轴；伤害招 `roles.damage.tip` 清空且不写用途；西游档零改动。 |
| `XTianqiRunewords.matches_skill` / `matches_cast_tier` | 调用方 79 处逐处核（`matches_skill` 67、`matches_cast_tier` 12，`git grep -nE '[^[:alnum:]_](matches_skill\|matches_cast_tier)[[:space:]]*\(' -- '*.gd'`） | `normal`/`ult`/`single`/`aoe` 全限 `role == "damage"`，`single`/`aoe` 改走 `actual_scope`；`matches_cast_tier` 排除 `free_action`；西游档走旧分支零改动。 |
| `XTianqiSkillPeak.effect_kind` / `heal_mult` / `revive_add` / `overheal` / `cost_rate` / `top_saving` | 调用方 61 处逐处核（`git grep -nE '[^[:alnum:]_](effect_kind\|heal_mult\|revive_add\|overheal\|cost_rate\|top_saving)[[:space:]]*\(' -- '*.gd'`） | `_takes_carry` 排除 `is_followup_sub` 且限定普攻或伤害凡技；非伤害用途判断走 `role_of`，13 级极限按用途走，西游档隔离不变。 |

## 测试与验证

- **没跑云端**：按派单「测试用 并行测试.py --jobs 1；整套归合批」，本分支未推云端选测与全量回归。
- **静态校验**：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇技能归并生成.py --check`：通过（退出码 0）
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `python3 03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py SkillCategoryRules`：7/7 通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：137 个脚本、1502 个函数全齐（退出码 0）
- **本机 6 场指定 Godot 专项**（`并行测试.py --jobs 1`）：
  - `xiyou_tianqi_skill_category.tscn`：50/50
  - `xiyou_tianqi_skill_level.tscn`：57/57
  - `xiyou_tianqi_skill_affix.tscn`：98/98
  - `xiyou_tianqi_skill_peak.tscn`：97/97
  - `xiyou_tianqi_runewords.tscn`：46/46
  - `xiyou_tianqi_runeword_sigs.tscn`：48/48

## 本分支提交

- `f148a65b8` T897: 治疗复活辅助双轴分档数据、XTianqiSkillCategory 查询与筛选接口及校验
- `5469ec3b5` T897: 全库战斗判类改问双轴（档次×用途）并补齐专项测试
- `f31082f31` T897: 添加交付单 luiluu_t897.md
- `c69252f33` T897: 补齐发行空壳特例（actual_scope／state_level）并更新交付单
- `18d759123` （快进合入 `luiluu/t893` 含 `luiluu/t884`、`luiluu/t886` 定稿头，零改 `ui/`）
- `4ae7717b2` T897: 补扣血自倒与不占行动两条通用规矩、删伤害冗余提示并并入五处战斗判定
