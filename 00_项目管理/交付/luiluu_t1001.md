# 交付：luiluu/t1001

- 车道／工作者：T1001 口语文字落地＋收红／cc（落地：Sonnet 5.6；收红：Opus 5.6，medium）
- 状态：可合并

## 变更记录草稿

## 2026-12-30 【cc·T1001·未经审查】启封口语文字按定稿改写，读字的代码跟上新写法（dev.待定）

- 玩家可见：装备、技能、状态、首领、工坊的口语说法改成短句书面写法；「普攻 N 套」改为「普攻 N 次，末次伤害 X%」；「给技能」改「捆仙」。（文字待小A 审）
- 玩家可见：治疗、复活、护盾说明抬级后数字跟着涨（改字后一度停在一级的数）；六条老卡面顺带对上实战数。
- 结算没有变：改字前后同种子 6 队各打两层，7,623 项逐项一致。
- 代码里靠说明文字认效果、换数字的地方全部过了一遍，认不出新写法的十多处已改，旧写法照认；新专项 `xiyou_t1001_text_readers` 盯着「新旧两种写法认出来一样」。
- 删掉旧存档补偿的免费刷新封印及入口（连带：降难度时的免费重封）。查过设计记录，确是旧档补偿，见下文。
- 穿云弩「稳定伤害」的「稳定」是规则（固定值、不浮动、不暴击），保留。
- T979 核查 P2-2 的 11 处技能说明补齐；已合 T979 定稿、1230b、1230c（冲突只有爆裂火球一句的文字，取本单定稿；T1003 的回合数和结算照主干）。
- 返修 2：「仪式：神光」「仪式：恶魇」不再误写「必中」；甚尔「敏锐五感」的无视双抗改成实际的 10%；离火等说明跟着开关走；残留口语（自己、最多、翻倍、打完等）清到 0。（文字待小A 审）
- 测试：约 70 场旧断言换成新句；和原版逐字比的专项先用 `tests/lib/reword.gd` 把改过的整句换过去再逐字比，没有放宽。

## 交接板

- 下一步：小A 审文字；核查方重点看「读字的代码」一节。
- 用户试玩说明：文字变化，玩法不变（旧存档补偿入口除外）。
- 需要用户决定：无。

## 进度账

- 无变化（只改字和认字）。

## 零、返修 2（2026-12-30，按核查报告 15 条）

**15 条全部按报告的句子替换**，两句有异议：

- 5670「最大生命 100%」：实算是物攻×1＋最大生命 **1%**（coef 2，atk 0.5、mhp 0.005），卡面写 1%。
- 10267「抗性上限计 70%」：实算每层无视物抗 5%、上限 3 层，合计 15%；七成是另一道封底，三层碰不到。卡面写「上限 3 层（合计 15%）」。

**判定词对实算**（全部技能卡最终生效层，对 hitType、必中标记、穿透值和备注标签）

- 必中：改动行里只有 2704、2709 不符，已去掉。另有三招带条件的必中（小猫斩、星剑「耗去识破则必中」，五条悟领域内术式）代码里确有，成立。
- 无视双抗／物抗／系抗：逐条对过，只有甚尔「敏锐五感」不符：原写「双抗最多按七成计算」，实算是无视 10%（`core/toji.gd:303`），释魂刀自带 30%、不叠加。已改。
- 闪避：只有「敏锐五感」一条，主技能和武器库确实不会被闪避，成立。

**通用断言**（`xiyou_t1001_text_readers` 的 `reader_keys_hit`）

- 从 26 个读字文件抽出 733 条钥匙（正则按最外层「|」拆开，一支算一条；加上 contains、replace 一类的关键句），每条在现行文案里至少命中一处，否则红。
- 名单 `tests/fixtures/text_reader_idle.json` 记着 73 条**配不上原始文案**的：72 条在改字前的主干上同样配不上（代码自己拼的句子、别档写法、早先留下的死分支，没逐条判是哪种），1 条（「减伤效果」）读的是代码自己拼的行。名单只减不加：名单里的又配上了或代码里没了也会红。
- 撤掉离火的修法，这条和 `fire_book_follows_switch`（接线关掉时卡上不许写炎帝回魔）都会红，验过。
- 它另外抓出两处真漏网：仙道护甲「仙道·破虚」、专属词条 w35 的「圣光护盾」换句，都已修；顺手删了 4 支改字后再也配不上的旧写法。
- 局限：只查「有没有命中」，不查「命中得对不对」。

**禁词扫描**

- 范围：启封全部技能、状态、武器、防具的卡面成品（经过真实的卡面函数，动态拼句也在内），加 `core/tianqi*.gd`、启封界面脚本和数据表里的玩家可见字面量。
- 结果：启封自写的句子 **0 命中**。扫出来剩下的都不是违规：名字里带的（爱你万年、丢你蓝毛女仆、再看抽你、你就是歌姬吧、我不到啊、不死之身、元素名等）、「立即」「施放技能」里的字、数量按钮上的「最多」、开发用报表。
- **没动的**：人物对白、装备背景短句，以及约 150 条镶嵌石、药水、变身卡等**两档共用的道具原文**（「攻击力」「几率」「你」），按不动区处理。技能、状态、装备卡上的共用原文，在显示层换词（`ui/skin/stat_words.gd`），原数据不改。

**结算**：全库技能、状态、武器、防具的非说明字段前后一致；只有「能否再放」两处由真变假（10294、10649 说明改成「每场限 1 次」），都是被动，不会被回响，结算不变。这次没有重跑同种子对照（上轮 7,623 项差异 0）。

**测试**：本机逐场跑直接相关的 61 场，末次全部通过。首轮红 6 场：
- `tianqi_skills`、`tianqi_t838_retune`、`tianqi_weak_1a`、`yunshang_shop`：断言还认旧句，换成新句，没有放宽。
- `tianqi_skill_category`、`tianqi_state_text`：抓到状态详情里不许出现「倍率」，改文字为「招式伤害提升」。
- 另有 8 场的旧断言在跑之前先搜出来换掉（t962_fix1、card_cast、gear_card、skill_uses、stat_text、t566、t644、t949）。
- 合入主干 948f8a6a2（合批 1230e）后重跑 13 场，全部通过；冲突只有 `t955_debuff_terms` 一行断言（数字取主干 225%，句子取本单）。其余场次是合主干前跑的，没有重跑。
- 技能面板已重导，硬校验 0 处违规；天启篇数据校验、启封用词扫描、语法检查全部通过。

**云端**：返修 2 未推云端，留给合批；上轮 8bca726b1 七组 144 场全绿。

**截图**：装备卡、技能页（16:9、20:9）已重拍并看过。

## 一、基线：红是哪来的

红名单 50 场在 T979 定稿 f183ddb3e 上重跑，**50 场全过**（云端 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52767277961 ）。所以没有「原来就红」的，红全是本分支改字带来的。
另补跑 85 场跟改字有关、不在红名单里的，又查出十几场红（异化工坊、异化配置、指引、谷雨界面、属性折算、芙空 K1、圣诞奖励、弱者专属 B1／1C、元素效果、动作序列状态、角色进阶、队伍状态、真气），一并收掉。

## 二、两处「数对不上」的根因

| 现象 | 根因 | 结算 |
| --- | --- | --- |
| card_cast 倍率和实际差 ×1.11；t549 卡面 ×127.5% 对期望 75% | 卡面折算把属性名认成「敏捷」，改成「行动速度」后认不出，折算倍数没乘进卡面。`core/tianqi_base.gd` 补认新名字 | 没变，错的只是卡面 |
| card_cast 5853 差 ×0.85 | 同一处不认「物抗／魔抗」 | 没变 |

## 三、逐场归类

「断言」＝断言比的是旧句子，换成新句（数字、条件照核）；「代码」＝读字代码认不出新写法或填错位置，改代码；「文字」＝测试抓对了，改文字。

| 场次 | 归类 | 改了什么 |
| --- | --- | --- |
| t549_gear_skills、card_cast | 代码＋断言 | 折算认行动速度、物抗、魔抗；旧句换新句 |
| skill_category、gear_card、t955、state_text、state_live、heal_rec | 代码＋断言 | 公式清洗、属性上色、封顶判断、重伤两句统一；旧句换新句 |
| skill_text | 代码＋断言 | 治疗／复活／护盾／消耗换数认空格和「最大生命」 |
| t681_3c、brand | 代码＋断言 | 道法破甲、护法说明的填数次序跟着语序改（曾显示「替生命低于 2% 队友」）；断言加强到两个数各在自己位置 |
| t838_retune | 代码 | 钝锋上限：换字代码找的是旧句，卡面写成 +25%，实战是 +15%；已认新句 |
| weak_1c（名单外） | 代码＋断言 | 万丝缠身换单体时，「缠意每层」那句没删掉；已认新句并补断言 |
| fabao_card_t588、fabao_rework、t678 | 代码＋断言 | 法宝进化行认「N 级进化为」；心钢、盛名进度去重（原来重复三遍） |
| affix_text、suit_fixed、alien_gear、t781、opening | 文字＋断言 | 双层括号、重复句、末字单独成行 |
| t986_kind_match、growth_forge 一系 | 文字 | 西游档分支两行还原原文 |
| fukong_k1（名单外） | 文字 | 9 条说明超 35 字，收短，条件和数字不丢 |
| secret_books（t1001_text_readers 盯） | 文字 | 上一棒有 6 本秘籍串成了别本的效果，按原义改回 |
| 1320 号状态（state_text、state_live） | 文字 | 两处写法统一为「无数值效果」 |
| yunshang_shop、orb_shop_ui、alien_workshop、guide、guyu_ui、alien_config、actor_advanced、party_status_panel、zhenqi | 断言 | 跟原版逐字比：先把改过的整句换成新句，再逐字比 |
| t564、t644、t655、t662、t663、t566、t760、t764、t778、t848、t957、battle_rules、burn_sword、card_variance、element_fabaos、gongfa_shop、old_state_resist、pool_text、qiyin_equip、skill_uses、skills、xinmo_traits、ui_skin_3a、ui_skin_card_k、ui_skin_card_o、xmas_t844 | 断言 | 旧句换新句 |
| t870_stat_fold、xmas_rewards、weak_b1、element_effects、t899_seq_states、t662 龙气卡、t931_weapons（名单外或二次收紧后） | 断言 | 旧句换新句 |

## 四、「读文字认效果」的地方（全仓）

办法：①抓出所有对说明、备注、词条做正则、contains、replace、split 的语句，用改字前后的全部句子各喂一遍，比结果；②抓出代码里所有中文字面量，凡是旧文字里有、新文字里一条都没有的逐个看（钝锋、万丝缠身就是第二遍抓到的）。

| 位置（`modes/xiyou/` 下） | 读什么 | 结果 | 谁盯着 |
| --- | --- | --- | --- |
| core/tianqi_base.gd 折算 | 伤害行里的属性名 | 已改 | text_readers fold、card_cast、t549 |
| core/tianqi_skill_text.gd 抬级换数 | 治疗、复活、护盾、消耗、抗性百分比 | 已改（66 条治疗复活说明受影响） | text_readers shield／heal／effect |
| core/tianqi_weak_affix.gd | 属性名、专属词条的替换键 | 已改 | text_readers、weak_b1 |
| core/tianqi_weak_b1c.gd | 万丝缠身删「缠意每层」 | 已改 | weak_1c（新补） |
| core/tianqi_breaker_weapons.gd | 钝锋上限那句 | 已改 | t838_retune |
| core/tianqi_skill_category.gd | 公式清洗、附加从句、冷却去重 | 已改 | text_readers、skill_category |
| core/tianqi_gear_card.gd | 上色、分类、封顶判断、状态保留句 | 已改 | text_readers、gear_card |
| core/tianqi_brand_realm.gd | 填数次序 | 已改 | t681_3c |
| ui/help_card.gd、ui/growth_help.gd | 进化行、进度去重 | 已改 | fabao_rework、t678 |
| core/tianqi_skills.gd parse_meta（影响结算的一处） | 冷却、对象、消耗、限次 | 新旧结果一致，未改 | 全库技能对照 |
| ui/skin/stat_words.gd、stat_text.gd | 显示换词 | 新旧都认 | stat_text、t979_words |
| core/zhenqi.gd、core/tianqi_fukong*.gd 的 replace | 自己拼的句子 | 一致 | 芙空、真气各专项 |

全库技能、装备、状态、道具的非说明字段前后对照：差异 0；唯一一处派生值不同是 8001 号技能「能否再放」由真变假（说明多了「每场限 1 次」），它是被动，实战不放，没有影响。

## 五、「降难度时免费重新封印」该不该删

**删得对，是旧档补偿。** T446 验收写的是「老档不没收进已封＋一次免费自选」；D274②、D282／T475 只要求超量封印不丢书；T475 核查 R1 写明游戏里没有降难度的入口。启封没有旧存档，入口也走不到。超量封印的上限处理（`enforce_caps`）还在。

## 验证

- 同种子对照：四战士一组、两辅两战一组，各 3 队、每队 16 层和 30 层，共 12 场；4w 3,965 项＋2s2w 3,658 项，差异 0。合入合批 1230c 之后，拿主干 144c1c139 和本分支又重跑一次，仍是 0。
- 语法检查、启封用词扫描（未豁免 0）、工具回归、天启篇数据校验、测试发行空壳：语法检查 1,831 个脚本 0 问题；用词扫描未豁免 0；数据校验全部通过，面板硬校验 0 处违规（合主干后重跑）；工具快速回归全部通过、测试发行空壳通过（合主干前跑，之后没动过工具和空壳表）。
- 云端：合主干后的 8bca726b1 分七组跑 144 场（红名单 50 场＋跟改字有关的＋1230c 带进来的），**七组全绿**：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52791310984、https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52791320783、https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52791357686、https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52791526336、https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52791573581、https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52791584216、https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52791593475。之后只加交付单。
- 选测：应选 895 场，超过 60，**留给合批**。
- 截图 11 张：在工作树外的交接目录 t1001_交接，未入库；每张看过，没有裁字和旧词。攻击按钮那张是斩风＋连击道法真配出的 250%，写「普攻 3 次，末次伤害 50%」。

## 没做／偏离

- **共用文件的字，西游档也跟着变了**：指引、圣诞、天衣铺、宝珠坊、首领状态、法宝吞噬、真气、角色进阶、队伍状态。依据是西游档已停更（D572），请协调知悉。
- 仍写旧属性名、没改的：`core/xinmo_traits.gd:24`、`ui/skin/tianqi_skin_show.gd:238`、`core/training.gd:12`（显示层会换词）；`battle/side_status.gd:124` 只用于排序。
- 状态说明里「所受伤害」和卡面「承伤」并存，用词表两个都许，没统一。
- 惠惠 10007 挂的 10826 号状态，返修 2 已由「趴下」改名「眩晕（真·爆裂魔法）」，与卡面一致。
- 渡鸦「冥河穿刺」一张卡上并存「魔抗穿透上限 30%」和共用原文的「上限 90%／95%」，「战斗进化」并存「上限 10 层」和「上限 3 层」：原来就有的矛盾，本单只换了说法，没判哪句该删。
- 部分数据里数字和单位半边空格（约 190 处），卡面已规整，玩家看不到，没动。
- 新手套装的组件里列着一件「测试衣服」，是原来的数据，不是本单带来的，没动。

## 可优化（流程／工具／效率）

- 已做：`tests/lib/reword.gd`，和原版逐字比的专项以后改字都用它，写一条窄规则即可（不用就删引用）。
- 建议：改字的单收工前固定做两步，各约一分钟：代码里的中文字面量「旧文字有、新文字没有」扫一遍；测试和参照同样扫一遍。本单十几场名单外的红和 2 处真错都是这样抓到的。归工具车道。
- 建议：判红只看 `TEST_RESULT` 的通过数等于总数，别数 FAIL 行——有些专项不打印 FAIL。

## 动了的共用函数和开关

| 函数／开关 | 调用方 | 逐处结论 |
| --- | --- | --- |
| `tianqi_secrets.gd` seal_cost／seal／_write_actor／enforce_caps／fill，删 has_free_pick、finish_free_pick、on_battle_start | seal_cost 的第二参 a 去掉，游戏 0 处、测试 4 处传参都已改；seal、enforce_caps 游戏外部 0 处直调；fill 1 处；_write_actor 4 处；三个删掉的函数全仓 0 处残留 | 只去掉免费封印这条支路；花精魂、超格收进已封、不丢书都照旧（secret_books、虚拟玩家已按新参数） |
| `tianqi_secrets.gd` 界面六函数 ui_card_actions／ui_confirm_spec／ui_exec_action／ui_action_toast／ui_slot_text／ui_accept_hint | 9 处，全在技能页（`ui/skill_scene.gd`、`ui/skin/skin_skill_page.gd`、`skin_skill_cards` 一系） | 去掉「免费封印」「结束免费期」按钮和提示；技能页取消、切角色时不再调结束免费期 |
| `battle_logic.gd` setup | 全部开战处 | 只删一行 on_battle_start（清免费标记），别的没动；同种子对照差异 0 |
| `tianqi_attack_line.gd` card_rows | 游戏 3 处、测试 5 处 | 只改显示的字；末次按 plan() 的零头算，与实战一致 |
| `tianqi_base.gd` 折算用的正则、`tianqi_brand_realm.gd` daofa_skill_view | 折算各调用处；1 处 | 只多认新属性名、填数次序跟语序；旧写法结果不变（text_readers 盯） |
| `tianqi_gear_card.gd` _state_calc、state_effect | 2 处；游戏 7 处、测试 7 处 | 只影响状态卡显示；新旧写法结果一致 |
| `tianqi_skill_category.gd` _parse_attach_clause、_tidy_prose、_tidy_rows、build_skill_card、clean_formula_text、compress_skill_meta | 8／21／1／1／2／1 处 | 只影响技能卡显示；全部主动招面板重导，硬校验 0 处违规 |
| `ui/help_card.gd` _apply_fabao_scale_rows | 1 处 | 法宝进化行认「N 级进化为」；只影响显示 |
| 其余 184 个有改动的函数／常量块 | — | 脚本去掉字符串和注释后逐个比，代码与主干完全相同，只换了字 |

## 本分支提交

- fe157979b、8b16f673e、98ca624d0、b278360ac、2ffdd4f9e、f437595bf 起的落地提交；373998098、d12722cb3、30732f34f、195db3656（合 main）、f6b4b04aa、15e57595d、f0774a667、fd48ebc2a、fe98ac58e 及其后的收红提交
