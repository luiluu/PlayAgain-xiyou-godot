# 交付：luiluu/t893

- 车道／工作者：T893 技能类别做成完整系统（小A，gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-24 【小A·未经审查】T893 文字再收一轮：按五条规则统一伤害/附加/资源名/空格、49 招实打段数核对、硬校验 0 违规与 16 张精修双端图（dev.待定）

- 依据：协调 12-24 文字精修指示（一、伤害行固定格式与主目标/其余分两行、浮动放行尾、说明移附加；二、49 招重复段数以实打为准核对；三、附加行去重复/统一状态/单行 ≤ 30 字/清程序话与大白话；四、资源名统一最大生命/最大魔法/TP；五、中文与数字/±/% 留空格；把一/三/四/五写进校验且故意写坏各一条能红；重导 1336 招表并重拍 8 招双端图；只改字和显示、不动数值、西游零变化）。
- **规则一（伤害行固定格式）**：`core/tianqi_skill_category.gd` 新增 `_format_damage_bucket`、`_clean_one_damage_expr`、`_scale_formula_div`：单段统一 `物攻 ×3`，多段统一 `每段 物攻 ×0.6 · 5 段`，主目标与其余自动拆两行（`主目标 …` / `其余 …`），浮动统一行尾 ` · 浮动 ±N%`，全部「合计/共几段/中文数字段/括号段」归零且分号/句号/括号内附加说明移至附加行；`skill_rework.json` 补全 `10326`/`10335`/`10336` 删除旧原版 `基础护盾/基础治疗/冷却` `note_sub` 与 `6032`/`6036` 删除旧 `\c[2]特性:前置条件` `note_sub`。
- **规则二（49 招伤害行重复段数实打核对）**：以 `xiyou_tianqi_card_cast` 实打 43 招＋其余 6 招源码/序列逐招核实，**全部 49 招代码实打段数均正确（0 招代码错误）**，修复 `raw_scope - 2` 误将 `195`/`7116`/`7467` 目标数（2/2/4）覆盖总段数（实打 6/4/8）的问题；完整 49 招对照表已入库 `03_再刷重制_Godot/04_验证/T893_技能类别/第四步核查清单.md` 第六节。
- **规则三（附加行精简、≤ 30 字与清程序话）**：删尽「此技能为 1-30 技能」「视为 45 级技能」「攻击对象：」「你可以」「强制释放变为」「命中时附加」「并附加」与标签/段数重复句；状态统一 `状态名　概率　回合`（100% 省略概率）；复合句自动拆行；74 招老散文与招式描写经 `skill_categories.json` `panel_overrides` 精炼（描写归上面 `desc`，附加行单行全部 ≤ 30 字，含 `5496`/`6032`/`7128`/`195`/`7116`/`7467`/`543`/`11508`/`7327` 等）；仅 1 条例外登记于 `03_再刷重制_Godot/04_验证/T893_技能类别/面板校验例外.json`（`10780 黑日焚界·蓄焰` 为准备回合入口招，自身不产生伤害）。
- **规则四与五（资源名与空格统一）**：全面板统一 `_norm_resources`（`最大生命`、`最大魔法`、`TP`，消除 `生命上限`/`魔法上限`/`最大MP`/`MP不足`/`蓝量`/`点TP`）与 `_space_cjk_num`（中文与数字、`±`、`%` 之间留 1 半角空格）。
- **自动化硬校验**：`03_再刷重制_Godot/03_转换工具/导出技能面板.py` 新增 `--check`、`--check-only`、`--self-test` 并接入 `天启篇数据校验.py`；15 条故意写坏样本全红、全库 1336 招 **0 处违规**；重拍 8 招（195、7116、7128、5705、4753、10641、5496、10336）双端 16 张新图存入 `03_再刷重制_Godot/04_验证/T893_技能类别/polish_shots/`。
- 玩家可见：启封篇 1336 个主动技能面板伤害行、附加行、资源名与空格全面统一（无合计/重复段数、主目标/其余分两行、浮动放行尾、单行附加 ≤ 30 字、无大白话与程序话），西游档零改动。

## 2026-12-24 【小A·未经审查】T893＋T897 增量核查返修与 T892 复核小改并入：去截断折行、战斗弹窗防连发误放、四份卡面专项全绿、定案改名与 22 张双端图（dev.待定）

- 依据：`T893_复核.md`「增量核查」一节（P1×2、P2×5、P3×5、项目经理点名 7 处、2 项定案）与 `T892_复核.md`「增量复核（第二轮）」末节（P2-10、P2-11、P3-5/6/8/9/10、玛莎断言 178 行）；已合入 `main` `9208882cd`（dev.1097）与 `luiluu/t892` `2d836edff`（冲突按复核第五节解完：先 `XStatText.show()` 再扫状态名与折行，保留 `tp_gain` 与 `fold_r`）。
- **T893 增量核查 P1/P2/P3 全修**：
  - **P1-1（去 16 字截断、伤害倍率永现）**：`core/tianqi_skill_category.gd` 删除 16 字硬截与省略号，长附加句直接自动折行；补 `m_cb_multi`（通用书多段随机倍率提取）与 `_fallback_damage_line` 兜底，全库 1336 招自动检查（`step4_no_truncation_brackets_and_damage_present`）保证无 `…`、括号成对、伤害招必有倍率。
  - **P1-2 & P2-5（战斗弹窗防连发误放＋真战斗专项）**：`ui/skin/skin_card.gd` `_input` 新增 `_popup_hold_actions` 与 `_popup_swallow_mouse_up`，弹窗开着时直接在 `_input` 拦截鼠标左/右键、触屏及全部键盘/手柄键（含长按 echo 与松手前锁），绝不穿透战斗列表放招或退列表；`tests/xiyou_tianqi_skill_category.gd` 将旧假断言替换为真 `XBattleScene` 监听 `_picked` 实测（覆盖确定/取消长按、I 聚焦长按、方向键/Shift、右键/左键/触屏）。
  - **P2-1 & P2-2（本招同族状态优先＋优先本招回合）**：`core/tianqi_state_tip.gd` `find_spans` 按 `_state_family`（去等级尾号＋灼烧＝灼伤）优先匹配本招所挂状态且有同族时禁走全局兜底；`_extract_inline_turns` 透传 `turns_override` 到 `XSkinCard` / `XSkinGearDetail` 所有 `open_state_popup` 调用处。
  - **P2-3（四份 `xiyou_tianqi_card_cast` 专项全绿）**：`tests/xiyou_tianqi_card_cast.gd` 接入 `tag_target` 范围读取、`_pick` 兼容「随机 N 名/段」、识别「攻击 N 个不同敌人」为 `some`；`tianqi_skill_category.gd` 对 MV 随机 2~4 名（`scope 4..6`）补出段数；四份全绿（13/13、3/3、3/3、3/3）。
  - **P2-4（重导最终表＋导出脚本入库）**：新建 `03_再刷重制_Godot/03_转换工具/导出技能面板.py` 并以最终头重导 `全技能面板导出.tsv`（经 `XStatText.show()`，含 T897 最终头 8 招天技档次）。
  - **P3-1～P3-5**：登记 561/1179/2095/4825 状态别名；手柄去掉 `JOY_BUTTON_BACK` 只留 `R3`；弹窗拦截杂键且右键取消；`ui/skin/skin_skill_page.gd`＋`ui/skin/skin_list.gd` `sub_spans_fit` 为 1280 列表用途字留宽（实机「旧弦羁绊 ✦ 天技 复活」完整可见）；643/1311 状态改实读 `<DoT Formula>`/`<Custom Confirm/React>` 去「系数」与硬编码 13%/26%。
- **项目经理点名 7 处与 2 项定案**：
  - 倍率统一 `×小数`（最多两位），占比去 `×` 留 `%`；剥离标签重复元素属性词与重复段数，统一 `每段 ... · N 段`（数字）；汉字与数字间补半角空格（全表缺空格 0 处、`×N%` 0 处）。
  - 万剑归宗（1233）写「随机 4 次，每次三段（共 12 段）」＋伤害行 `每段 物攻 ×0.92 · 12 段`；7128 改「二阶后自动施放」。
  - 定案 1（单体＋全体 16 招）：`core/tianqi_runewords.gd` 明确 `single_and_all` 按单体符文算，规则与说明写入 `skill_categories.json`。
  - 定案 2（复制版与再释放改名）：`tianqi_data/skill_rework.json` 经 `fields.name` 为 5837/5838/5868/5869 补「·再释放」（并删 5837 重复附加行），为 5891~5926 等带「复制版」启封主动显示名去掉「复制版」（编号与西游档 `Skills.json` 零改动）。
- **并入 T892 复核小改**：
  - **P2-10**：`skill_rework.json` 3493/3496 骨毒与 8044 亲母缠绕改为 `幸运×165%`、6013 元气弹余波折算 `144%`（全表复扫无他漏）。
  - **P2-11**：`core/tianqi_secrets.gd` 688/737 行多格秘籍按 `used + need - cap` 写「须先封印 %d 本」。
  - **P3-5/6/8/9/10 & 玛莎断言**：修 `ui/alien_workshop.gd` 锁条公式、`core/tianqi_alien_gear.gd` 绝缘代价、`ui/skin/skin_options_page.gd` 去同义重复＋吃药→用药、`ui/orb_shop.gd`/`qiyin_equip.json`/`tianqi_secrets.gd` 操作失败→未能完成、`tianqi_jinran_forge.gd`/`tianqi_secrets.gd`/`secret_books.json`/`general_books.json`/`天启篇通用书生成.py`/`trumpet.json`/`tianqi_fukong.gd`/`tianqi_miemiezi.gd`/`tianqi_fukong_alien.gd`/`alienation.gd`（包启封守卫）残余旧词，以及 `tests/xiyou_tianqi_weak_b1.gd` 178 行玛莎断言同步折算。
- 玩家可见：启封篇技能面板长附加规则完整折行不截断、伤害招必显倍率、倍率统一 `×小数`；战斗里点开或按住确定/取消操作状态说明弹窗绝不误放技能或误退列表；状态弹窗精准对应本招状态与回合；「旧弦羁绊」1280 列表完整显示用途字；「复制版」主动显示名清理、「·再释放」统一间隔点；多格秘籍封印提示准确显示需封本数；西游档逐字不变。

## 2026-12-24 【小A·未经审查】T893 第四步与复核收口：技能面板整块重排去大白话、点击状态名弹窗说明、D516 双轴 UI 接线与 45+ 招范围校准（dev.待定）

- 依据：Kyo 12-24 审图指示（去大白话、废「效果」/「再用 N 次升级」、点击状态名弹窗看说明、D516 治疗/复活/辅助归凡玄天双轴筛选）、T893 第三步复核报告 `T893_复核.md`（P1-1、P2-1、P2-5、P3-3、P3-4、P3-5）。
- **技能面板整块重排去大白话**（`modes/xiyou/core/tianqi_skill_category.gd` `PANEL_V2` 开关、`core/tianqi_skill_text.gd`、`ui/help_card.gd`、`ui/skin/skin_card.gd`、`ui/forget_skill_scene.gd`）：
  - 一项一行，左边两字名目（`消耗`/`冷却`、`等级`、`极限`、`伤害`/`治疗`/`复活`、`条件`/`武器`、`附加`、`成长`、`本场`、`特质`），右边只写数或精炼短句；连续同名目（如多行「附加」）只首行写名目、后续留空对齐；无内容整栏不显示；废旧大标题「技能等级」「基本信息」「效果」「伤害怎么算」。
  - 「再用 N 次升级」全库 0 处，改同行「熟练 已用 / 需要」（实读 `XSkillMastery.uses` 与 `usage_max`），满级或随他招时不显示；有装备加成写 `等级　12 / 13（10 +2）`。
  - 全部倍率写乘好结果，无「折算」「先乘」「再按」「上面的」（已核实超震声波 `fold_stats` 0.5×1.6×6 = 4.8 且 `pass_attack` 取 `max(atk, mat)`，卡面 `物攻 ×4.8 ＋ 魔攻 ×4.8` 与战斗实算 100% 一致）；13 级极限行名目改「极限」、13 级前灰到了变金、全部极限句收短到一行放下。
  - 状态行改「名字　几率　回合」（几率 100% 不写）；超 16 字特殊规则压短句，完整细则与专有状态详述归 `detail_sections`（Y 详情 → 完整说明）；统一应用于说明卡、战斗选招、遗忘页、换装预览与人物图鉴。
  - D511 核对「标签两种、伤害一种」19 招（17 纯物理 + 2 纯魔法：5696 星光爆裂 ex-fb、8029 阴阳五雷）对齐 `XDamage._mixed_weights` 改为单抗性标签；全库 1336 主动技能面板实时导出（`03_再刷重制_Godot/04_验证/T893_技能类别/全技能面板导出.tsv`），自动扫查禁用句式与旧标题均为 **0 处**。
- **点击状态名弹出状态说明卡**（新建 `modes/xiyou/core/tianqi_state_tip.gd`；接入 `ui/skin/skin_card.gd`、`ui/skin/skin_gear_detail.gd`、`ui/help_card.gd`）：
  - 技能卡、战斗选招、图鉴、遗忘页、装备与词条详情页里出现的状态名均带状态色细虚线可点；弹窗复用队伍状态页数据源（`XPartyStatusPanel.description`、`XSideStatus.state_kind`、`XTianqiElementEffects.state_detail/removable_debuff`、`XTianqiBase.abs_entry`、`XBattler.floor_stackable` 及 `<Element Amplify>`/`<G_ShuXing>`/`<DoT Formula>`/`<Regen Formula>` 实读，不手写数值、不套娃弹窗）；无内容项不显示；补齐 19 个空说明状态实读（详见 `第四步核查清单.md`），并修正 `skill_rework.json["623"]` 状态别名对齐真名「治愈之歌」。
  - 手机热区高 ≥ 44px，弹窗避开点击行且不出视口安全区；支持键盘（`I`）与手柄（`Select/Back`、`R3`）移动焦点、确定打开、取消/点空白/再点/切技能关闭；战斗选招里点开消费确认键，绝不误放技能。
- **D516 六处 UI 接线与双组叠加筛选**（合入 `luiluu/t897` 最终头 `84c4b4a96`）：
  - `ui/skill_scene.gd`（`filter_skills`）、`ui/skin/skin_skill_page.gd`（`available_tiers`/`available_roles` 排成「全部｜凡技 玄技 天技｜治疗 复活 辅助」只显本页有的且两组可叠筛，列表行先画档次角标＋非伤害招用途原色字）、`ui/skin/skin_battle.gd`、`ui/forget_skill_scene.gd`、`ui/skin/skin_book_page.gd`、`ui/skin/skin_card.gd`（支持两行 `tip` 与用途原色分段渲染）全部切齐双轴接口。
- **第三步复核意见逐条收口**（对照 `T893_复核.md`）：
  - P1-1／P2-1：`skill_categories.json` 新增 `scope_overrides` 并升级 `XTianqiSkillCategory.scope_key`/`scope_text`/`battle_target_text` 接入 `XSkinBattle.target_text`，对报告第二节 45 招＋3 入口招（4755/4757/4759）＋3 实打单体（821/1055/1229）＋5 芙空/咩咩子招共 56 招，在标签、战斗选招面板、底部提示三处 100% 对齐并写入常驻专项断言。
  - P2-5：7 条短解释按报告第五节逐字改短去「怒气」（并同步 `天启篇数据校验.py`）。
  - P3-3：`skill_rework.json` 删 9963／9959／9962（主表与 T191 段）重复「混合属性」文字。
  - P3-4：`skill_rework.json` 经 `fields.description` 修正 821／1055／1229 启封风味句（西游档 `Skills.json` 零改动）。
  - P3-5：`ui/skin/skin_card.gd` 标签行固定 15px 不再缩字，手机横屏最长标签行（超震声波）按「 · 」优雅折两行。
  - （P2-2／P2-3／P2-4／P3-1 已按协调指示由 T897 最终头 `84c4b4a96` 处理并合入本分支。）
- 玩家可见：启封篇技能说明卡重排为简洁两字名目对齐表（去大白话与旧大标题、显示真实熟练度与乘好倍率），技能与装备词条中的状态名可点击／手柄键盘聚焦查看实时状态说明卡；治疗／复活／辅助在标签、列表和筛选条统一按「档次＋用途」双轴显示并支持两组叠加筛选；手机横屏超长标签行两行清晰展示不缩字；全库范围标签与战斗目标提示一致；西游档逐字不变。

## 2026-12-23 【小A·未经审查】T893 技能类别系统：唯一数据源、战斗判类统一、界面接线与全处文字同步（dev.待定）

- 依据：D512（技能类别单独优化成完整系统，名「普攻、凡技、玄技、天技、治疗、复活、辅助」）、D511（伤害仅物理、魔法、真实三类，混合写「物理/魔法」）、D513（13 级效果不单独起名、不显示「余势」二字，技能名前加「极限·」，行标「极限效果：」，「这招／此招／本招」一律「此技能」，小标题「伤害」）。
- A 类 12 招真实改类（`573e8a00d`）：经 `03_再刷重制_Godot/03_转换工具/天启篇技能归并_例外.json` 改型并重生成 `modes/xiyou/tianqi_data/skill_groups.json` 与 `03_再刷重制_Godot/04_验证/T869_技能归并/分类表.md`；系数零改动。
- 唯一类别数据源与查询模块（`d6a488c60`）：新增 `modes/xiyou/tianqi_data/skill_categories.json`（七类显示名／淡色／几何角标／短解释、内部键映射、7 条归类边界、14 条登记例外、284 招表外主动招）与 `modes/xiyou/core/tianqi_skill_category.gd`（`XTianqiSkillCategory`）；接入 `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 与单测；产出角标小样 `03_再刷重制_Godot/04_验证/T893_技能类别/角标小样.png`。
- 方案 B 战斗判类统一（`c9a8718ea`）：`XTianqiSkillPeak`（13 级极限加伤吃/耗、等级省耗）与 `XTianqiRunewords` / `XTianqiRunewordSigs`（符文之语数段、治疗判类、卓越余威）在启封档下统一读 `XTianqiSkillCategory`（排掉追加副招防与 `followup` 双匹配）；`runewords.json` 类别名改「凡技／玄技」「天技」；西游档零改动。
- 界面接线、全处文字同步与收尾修复（`4c006592d`、`dd06538db`、`b7c2333f1`、`2120a7267`、`435f43da8`、`0de696b24`）：
  - 技能名下一行合成标签「角标 类别 · 范围 · 伤害 · 元素」（治疗/复活/辅助省后两项；混合伤写「物理/魔法」；10 元素简写「全元素」），点击可展开／收起一句短解释（展开箭头用矢量三角绘制）；启封档去「伤害属性、目标、命中」三行与「暴击 可」（不能暴击写「不暴击」），魔耗／怒气／冷却合一行只写一次。
  - 技能页保留战技／魔法／功法分页不动，列表行与筛选条接入七类淡色与几何角标；战斗选招列表、人物图鉴（`skin_book_page.gd` 的 `skill_type` 与 `skill_row`）、遗忘页、13 级说明、`skill_rework.json`、`weak_affix_table.json`、`boss_status.gd`、`tianqi_fukong.gd`、`tianqi_weak_b1b.gd` 全处同步读唯一数据源；西游档界面与文字逐条不变。
  - `tests/xiyou_ui_skin_battle.gd` 补 `TestEnv.isolate("xiyou_ui_skin_battle")` 修复无头运行受本机 `codexBattleAutoDefault=true` 污染致 142 超时问题（干净 `main` `0eb78b6bf` 复现相同根因）；`tests/xiyou_tianqi_skill_peak.gd` 夹具固定 `orb_seed = 884002`（避开 `884001` 固定给 4 号掷出浓·哺主 +7 TP），连跑 20 次 `free_tp` 零失败。
  - 产出并逐张目检 20 张 1280×720 与手机横屏（2340×1080 触屏）验收图（存入 `03_再刷重制_Godot/04_验证/T893_技能类别/`）。
- 玩家可见：启封篇技能说明卡新增「类别 · 范围 · 伤害 · 元素」一行角标与可点击短解释、精简冗余行并合并消耗与冷却；技能页新增按七大类别筛选条与几何角标；战斗选招、图鉴、遗忘页、符文之语与 13 级说明统一使用「普攻、凡技、玄技、天技、治疗、复活、辅助」新类别名；西游档保持原样。

## 交接板

- 下一步：请协调复看本轮文字精修后的 1336 招导出表（`03_再刷重制_Godot/04_验证/T893_技能类别/全技能面板导出.tsv`）、49 招实打段数对照表（`第四步核查清单.md` 第六节）与 8 招 16 张双端新图（`polish_shots/`），确认后再送 cc 核查；随整套归合批由总装统一跑云端选测。
- 用户试玩说明：在启封档打开技能页、战斗选招、人物图鉴、遗忘页或装备详情，可见去大白话后的新技能面板（完整折行无截断、两字名目对齐、熟练度已用/需要、统一 `×小数` 倍率）、凡玄天＋治疗/复活/辅助双组可叠加筛选条，以及带状态色细虚线的可点击状态名（点击或按 `I`／手柄 `R3` 弹状态说明卡，战斗中长按/点击均不误放技能）；西游档界面与文案逐字不变。
- 需要用户决定：角标、配色、短解释集中在 `skill_categories.json`，面板重排有总开关 `XTianqiSkillCategory.PANEL_V2` 可一键回退；22 张 1280 与手机横屏实机图（原 8 组重拍＋原被截最长的 3 招 7128/5928/3928）存于 `03_再刷重制_Godot/04_验证/T893_技能类别/step4_shots/` 供 Kyo 复看。

## 合并与冲突处理记录

1. **合并 `luiluu/t886`（`23179a224` → `a27b19d61`；`3ca52af59` → `c5d396559`；`40fc77695` → `42147d3fb`；定稿 `6bc652803` → `18d759123`）**：
   - 前期 `分类表.md`/`skill_groups.json` 重跑归并生成器保留两边；定稿 `6bc652803` 合并冲突 3 处：`skin_list.gd` 兼留角标 `badge_cat` 与 `tail` 双色，`tianqi_skill_text.gd` 与 `tests/xiyou_tianqi_skill_text.gd` 保留第四步收短的极限句与 `PANEL_V2` 断言。
2. **合并 `github/main`（`0eb78b6bf` → `0718a6980`；`9208882cd` dev.1097 → `88d566300`；`542b04f79` dev.1098 → `e0c726450`）**：
   - `9208882cd` 冲突 4 处按复核第五节解完：`tianqi_weak_affix.gd` 留 `tp_gain` 与 `fold_r`、`skin_card.gd`/`skin_gear_detail.gd` 先 `XStatText.show()` 再扫状态与折行、`tests/xiyou_tianqi_weak_b1.gd` 同步玛莎 178/203 行折算断言。
   - `542b04f79`（含 T887 护盾极限效果）冲突 3 处解完：`tianqi_skill_peak.gd` 保留 T897 双轴 `_is_grouped_role` 用途判定与 T887 `shield_kind`、`tests/xiyou_tianqi_skill_peak.gd` 兼留 `key` 参数与 `orb_seed=884002`、`发行空壳特例.json` 保留两边全部登记。
3. **合并 `luiluu/t892`（`7f04282e2` → `651a0fe1d`；返修头 `2d836edff` → `da6389b3d`）**：保留两边改动与发行空壳特例登记，并按协调 handoff 在本分支一并收完 T892 二轮复核剩的 P2-10/11 与 P3 小改。
4. **合并 `luiluu/t884` 交付头（`3fa7607cd` → `94365f7a0`）**：`天启篇技能归并_例外.json` 保留 `"只强制放出": [7303]` 与本单 A 类 12 招改型并重跑 `天启篇技能归并生成.py`。
5. **合并 `luiluu/t897`（`c69252f33` → `fa0054774`；最终交付头 `84c4b4a96` → `04161695d`）**：双轴分档数据、查询/筛选接口与五处战斗判定以 T897 为准，同时保留本单 `scope_overrides`、P2-5 新短解释与第四步面板重排管线。

## A 类 12 招真实改类影响账（提交 `573e8a00d`，系数零改动，全员重量时一起看）

| 角色 | 技能号 | 技能名 | 原类别 | 新类别 | 13 级效果变化 | 词条权重变化 | 强度变化说明 |
|---|---:|---|---|---|---|---|---|
| 16 关羽 | 322 | 青龙斩 | 凡技（常规·多段或随机） | 玄技（爆发） | 破绽先手 → 极限加伤 +40% | 1 → 3 | 13 级不再首段 +30%，改为给下次凡技/普攻 +40%；不吃极限加伤；词条更易抽到 |
| 149 祈求者 | 9964 | 灵动迅捷·破甲连刺 | 凡技（常规·单体） | 玄技（爆发） | 熟手 → 极限加伤 +40% | 1 → 3 | 四张连招权重抬升、不再吃极限加伤改为给下次 +40%，全员重量重点看祈求者循环 |
| 149 祈求者 | 9965 | 磁暴连震·断法链 | 凡技（常规·单体） | 玄技（爆发） | 熟手 → 极限加伤 +40% | 1 → 3 | 同上 |
| 149 祈求者 | 9966 | 炽火流炎·裂地斩 | 凡技（常规·单体） | 玄技（爆发） | 熟手 → 极限加伤 +40% | 1 → 3 | 同上 |
| 149 祈求者 | 9967 | 熔岩重锤·陨星砸 | 凡技（常规·单体） | 玄技（爆发） | 熟手 → 极限加伤 +40% | 1 → 3 | 同上 |
| 176 云裳 | 10271 | 断锦·拆神 | 凡技（常规·单体） | 玄技（爆发） | 熟手 → 极限加伤 +40% | 1 → 3 | 13 级从熟手改给下次 +40%，不吃极限加伤，权重 1→3 |
| 178 亚托克斯 | 10318 | 震击 | 凡技（常规·单体） | 玄技（爆发） | 熟手 → 极限加伤 +40% | 1 → 3 | 同上 |
| 33 晴明 | 5434 | 尸鬼尽封 | 玄技（爆发） | 天技（大招） | 极限加伤 +40% → +80% | 3 → 3 | 13 级给下次凡技/普攻加伤翻倍；符文之语切天技并触发卓越余威 |
| 168 米拉 | 10146 | 解放·黑龙 | 玄技（爆发） | 天技（大招） | 极限加伤 +40% → +80% | 3 → 3 | 同上 |
| 119 千早爱音 | 5613 | 社交交涉 | 凡技（常规·单体） | 辅助（功能） | 熟手 → 11～13 级每级省耗 10%（满级合计 −50%） | 1 → 1 | 不再每级 +10% 伤害、不吃极限加伤，改为省耗；少量附伤不走输出成长 |
| 123 南宫恨·武道 | 6034 | 绵指扣穴 | 凡技（常规·单体） | 辅助（功能） | 熟手 → 11～13 级每级省耗 10%（满级合计 −50%） | 1 → 1 | 同上 |
| 123 南宫恨·武道 | 6035 | 离魂术 | 凡技（常规·单体） | 辅助（功能） | 熟手 → 11～13 级每级省耗 10%（满级合计 −50%） | 1 → 1 | 同上 |

（B 类例外已登记进 `skill_categories.json` `exceptions` 共 14 条，含杰诺 2358 维持天技、芙空 11519/11520 与咩咩子 11532/11541 按玄技系数维持玄技。）

## 方案 B 战斗判类统一：351 条变更按效果归类与增伤单列（提交 `c9a8718ea`）

完整 351 条逐招明细见 `03_再刷重制_Godot/04_验证/T893_技能类别/战斗判类变更名单.md`。总计 351 个技能号在启封档下战斗判类对齐唯一数据源（西游档 0 变更），其中**会让伤害变高共 253 号**（角色与共用 71 号＋通用技能书 182 号），非增伤 98 号。

| 归类 | 技能号数 | 伤害方向 |
|---|---:|---|
| 通用技能书凡技：补齐符文凡/玄加成＋吃 13 级极限加伤 | 93 | 增伤（全员重量重点看） |
| 通用技能书玄技：补齐符文凡/玄加成 | 88 | 增伤（全员重量重点看） |
| 角色招牌招与芙空/咩咩子凡/玄招：补齐符文凡/玄加成 | 45 | 增伤（全员重量重点看） |
| 替换普攻与芙空/咩咩子普攻：补齐符文普攻加成 | 17 | 增伤（全员重量重点看） |
| 角色天技/入口招（芙空 3、咩咩子 2、南宫恨 6044/6045）：补齐符文天技加成＋卓越余威 | 7 | 增伤（全员重量重点看） |
| A 类改天技 2 招（5434、10146）：符文凡/玄→天技＋触发卓越余威 | 2 | 增伤（全员重量重点看） |
| 通用技能书天技（6160 向神挥拳）：补齐符文天技加成＋卓越余威 | 1 | 增伤（全员重量重点看） |
| 表外辅助/治疗/复活招：补齐 1～10 级每级 −2% 省耗 | 49 | 非增伤 |
| 复活/辅助/伤招（含 4442 悦耳）不再误判治疗：去掉治疗系符文/套装/宝珠误触发 | 49 | 非增伤 |
| **合计** | **351** | **增伤 253 ／ 非增伤 98** |

## 进度账

- 无

## 可优化（流程／工具／效率）

- 已做：`tests/xiyou_ui_skin_battle.gd` 补 `TestEnv.isolate("xiyou_ui_skin_battle")`（避免本机开发 `options.json` 开着 `codexBattleAutoDefault=true` 时无头测试开战自动出手不弹 `cmd_win` 致 142 超时；回退＝删这两行）；`tests/xiyou_tianqi_skill_peak.gd` 固定 `orb_seed = 884002`（消除 4 号入队本命法宝随机掷出「哺主」器灵词条致 `free_tp` 偶现 +6/+7 TP；回退＝删这一行）。
- 建议：其余未调 `TestEnv.isolate` 的战斗界面测试（如 `xiyou_battle_ui.gd`）后续也可一并补隔离，防本机 `options.json` 干扰（不属本单范围，未动）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiSkillPeak._takes_carry` / `cost_rate` | `_takes_carry` 本文件 2 处；`cost_rate` 4 处（`git grep 'XTianqiSkillPeak\.cost_rate\|cost_rate('`） | 调用方 6 处逐处结论：均在启封档下统一读 `XTianqiSkillCategory`，西游档零改动；`xiyou_tianqi_skill_peak` 20 次连跑 `free_tp` 全过 |
| `XTianqiRunewords.matches_skill` | 4 处（`tianqi_runewords.gd` 1 处、`tianqi_runeword_sigs.gd` 3 处，`git grep 'matches_skill('`） | 调用方 4 处逐处结论：新增可选参数 `actor = null` 保持向后兼容，启封档统一读 `XTianqiSkillCategory` 且排掉追加副招；`xiyou_tianqi_runewords` 46/46、`xiyou_tianqi_runeword_sigs` 48/48 |
| `XSkinBookPage.skill_type` | 1 处外部调用（`tests/xiyou_ui_skin_card_p.gd:292`）＋本文件 `skill_row` 1 处（`git grep 'XSkinBookPage\.skill_type('`） | 调用方 2 处逐处结论：启封档主动技改读 `XTianqiSkillCategory.display_name`（米拉黑龙段保留 `黑龙·` 前缀），被动／光环与西游档保持原样；`xiyou_ui_skin_card_p` 105/105 全过 |
| `XSkinBattle.decorate` | 2 处（`battle_scene.gd` 技能／物品列表装饰，`git grep 'XSkinBattle\.decorate('`） | 调用方 2 处逐处结论：仅 `not items and XTianqiSkillCategory.on()` 时写入可选 `cat_key` 与空 `desc` 兜底，西游档与物品列表零改动；`xiyou_ui_skin_battle` 69/69 全过 |
| `XHelpCard.skin_card_data` | 21 处（`git grep 'XHelpCard\.skin_card_data('`） | 调用方 21 处逐处结论：新增可选参数 `tag_actor = null` 保持兼容，仅在 `kind == "skill"` 且 `XTianqiSkillCategory.on()` 时附加 `category_tag`，西游档与非技能卡原样；`xiyou_help_card_sections` 35/35、`xiyou_tianqi_skill_category` 34/34 |
| `XSkinCard.setup` / `_gui_input` | 15 处（`git grep -E 'skin_card\.setup\(|card\.setup\('`） | 调用方 15 处逐处结论：未传 `category_tag` 时清空不绘制，仅技能卡带 `category_tag` 时画合成标签条并响应点击展开／收起短解释；西游档走旧 `XHelpCard` 不经过 |
| `XSkinList.fit_text` / `XSkinSkillPage._row` | `fit_text` 53 处（`git grep 'XSkinList\.fit_text('`）；`_row` 本文件 1 处 | 调用方 54 处逐处结论：`fit_text` 与 `sub_spans` 新增可选 `badge_cat` 与 `tail` 双色渲染仅在传对应键时生效，不带该键的原调用全部原样；技能页与遗忘页已实测并通过截图核查 |
| `XTianqiSkillCategory.PANEL_V2` / `build_skill_card` / `scope_key` / `battle_target_text` | `PANEL_V2` 2 处、`build_skill_card` 1 处（`help_card.gd`）、`battle_target_text` 1 处（`skin_battle.gd:247`）（`git grep 'PANEL_V2\|build_skill_card\|battle_target_text'`） | 调用方均受 `XTianqiSkillCategory.on()` 守卫，西游档永不进入且 `PANEL_V2 = false` 可一键回退；`xiyou_tianqi_skill_category` 54/54、`t892_west_diff` 1/1 |
| `XSkinBattle.target_text` | 2 处（`skin_battle.gd:69,293`，`git grep 'target_text('`） | 启封下调 `XTianqiSkillCategory.battle_target_text` 使战斗选招面板、底部提示、目标提示与标签 100% 同源一致；西游档走原 `SCOPE_TEXT` 零改动；`xiyou_ui_skin_battle` 69/69 |
| `XTianqiStateTip` / `XSkinCard` / `XSkinGearDetail` 状态弹窗 | `XTianqiStateTip` 8 处（`help_card.gd`、`skin_card.gd`、`skin_gear_detail.gd`，`git grep 'XTianqiStateTip'`） | 均受 `XTianqiStateTip.on()` 守卫，西游档零扫描零弹窗；启封下实读状态数据、≥44px 触屏热区、防遮挡安全区定位、键盘/手柄焦点、战斗不误放全过专项；`xiyou_ui_skin_card_j` 114/114、`xiyou_ui_skin_card_p` 106/106 |

## 验证

- **没跑云端**：按派单「整套归合批」，由总装合批（T892＋T893＋T897）统一跑云端选测。
- **静态检查与数据校验**（跑在最终代码提交 `5fceb63b9`）：
  - `python3 03_再刷重制_Godot/03_转换工具/导出技能面板.py --check-only`：1336 招一、三、四、五硬校验 **0 处违规**（仅登记 1 条例外：`10780 黑日焚界·蓄焰` 为准备回合入口招，见 `面板校验例外.json`）
  - `python3 03_再刷重制_Godot/03_转换工具/导出技能面板.py --self-test`：15 条故意写坏样本全部报红、2 条合规样本 0 报（退出码 0）
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（含 `skill_categories.json` `panel_overrides` 与 `全技能面板导出.tsv` 0 违规自检，退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：141 个脚本，1546 个函数都有（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1637 个 `.gd`，0 个问题（退出码 0）
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇技能归并生成.py --check`：退出码 0（跑在 `e0c726450`，`5fceb63b9` 未动归并表）
  - `python3 03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py`：268/268 OK（跑在 `6e86310b1`）
- **Godot 直接相关回归测试**（`并行测试.py --jobs 1`）：
  - 跑在最终代码提交 `5fceb63b9`（按协调要求只跑直接相关 4 场，**178/178 全绿**）：
    - `xiyou_tianqi_skill_category.tscn`：**57/57**
    - `xiyou_help_card_sections.tscn`：**35/35**
    - `xiyou_tianqi_skill_text.tscn`：**85/85**
    - `t892_west_diff.tscn`：**1/1**（西游档零差异对照通过）
  - 跑在 `e0c726450` / `6e86310b1`（`5fceb63b9` 只动显示文字与校验脚本，未动数值与战斗逻辑，前序 14 场均已全绿）：
    - `xiyou_tianqi_skill_peak.tscn` **98/98**、`xiyou_tianqi_skill_uses.tscn` **73/73**、`xiyou_tianqi_card_cast` 4 份 **13/13、3/3、3/3、3/3**、`xiyou_tianqi_weak_b1.tscn` **32/32**、`xiyou_tianqi_runewords.tscn` **46/46**、`xiyou_tianqi_runeword_sigs.tscn` **48/48**、`xiyou_ui_skin_battle.tscn` **69/69**、`xiyou_ui_skin_card_j.tscn` **114/114**、`xiyou_ui_skin_card_p.tscn` **105/105**、`xiyou_tianqi_secrets.tscn` **102/102**、`xiyou_t367_workshop.tscn` **54/54**
- **1280×720 与手机横屏（2340×1080 触屏）实机截图验收**：
  - 本轮文字精修 8 招 × 2 端共 **16 张** 新图（`03_再刷重制_Godot/04_验证/T893_技能类别/polish_shots/`，已逐张目检通过）：
    - `1280_p_195.jpg` / `phone_p_195.jpg`：195 飞雪剑法·连剑式（`每段 物攻 ×0.3 ＋ 敏捷 ×0.72 · 6 段` + `随机 2 次，每次 3 段`）
    - `1280_p_7116.jpg` / `phone_p_7116.jpg`：7116 水之呼吸·贰之型 水车（`每段 物攻 ×1 · 4 段` + `随机 2 次，每次 2 段` + `水车护流 2 回合`）
    - `1280_p_7128.jpg` / `phone_p_7128.jpg`：7128 水之呼吸·拾之型 生生流转 水龙（`每段 物攻 ×1 · 2 段 · 浮动 ±25%` + 协调样板三行 + `回复 10 TP`）
    - `1280_p_5705.jpg` / `phone_p_5705.jpg`：5705 凰霞风暴A.C.S 90%（`主目标` / `其余` 两行清晰、`最大魔法` 统一）
    - `1280_p_4753.jpg` / `phone_p_4753.jpg`：4753 万剑归二*灭（`每段 物攻 ×2 · 6 段` + `自己敏捷低于目标时 +30%` 移附加）
    - `1280_p_10641.jpg` / `phone_p_10641.jpg`：10641 虚式「茈」·放（`每段 魔攻 ×0.75／1.5／2.25 · 4 段` + 条件/附加清晰分行）
    - `1280_p_5496.jpg` / `phone_p_5496.jpg`：5496 作战模式（清爽重写、去大白话与「你可以」）
    - `1280_p_10336.jpg` / `phone_p_10336.jpg`：10336 璃壁（`消耗 最大魔法 8% 冷却 3 回合`、旧原版护盾系数残渣已彻底清除）
  - 上轮 22 张双端图（`step4_shots/`）与第三步 20 张双端图继续保留在 `03_再刷重制_Godot/04_验证/T893_技能类别/`。

## 本分支提交

- `573e8a00d` T893 A 类 12 招按规矩改类并重生成 skill_groups.json
- `d6a488c60` T893 技能类别唯一数据源、查询模块、校验与专项（不含界面）
- `c9a8718ea` T893 方案 B 战斗判类统一到 XTianqiSkillCategory 与 351 条变更清单
- `66541461b` WIP: T893 交付单初稿（A类12招账、方案B 351条归类与253增伤单列、实跑结果）
- `a27b19d61` T893 合入 luiluu/t886（23179a224）：分类表重生成保留两边改动
- `4c006592d` T893 第二步界面接线、全处文字同步、skill_peak夹具种子固定与测试
- `c5d396559` T893 合入 luiluu/t886 定稿头（3ca52af59）
- `dd06538db` WIP: T893 补发行空壳特例登记并还原技能页底栏3项提示
- `0718a6980` T893 合入 github/main（0eb78b6bf）：分类表重生成与发行空壳特例两边都留
- `b7c2333f1` T893 修 skin_book_page.skill_type 启封主动技改读类别数据（xiyou_ui_skin_card_p 105/105）
- `2120a7267` T893 补 xiyou_ui_skin_battle 测试环境隔离 TestEnv.isolate（避免受本机 codexBattleAutoDefault 影响，69/69）
- `435f43da8` T893 改 skill_peak 夹具 orb_seed=884002（避开 884001 给 4 号掷出浓·哺主 +7 TP）
- `0de696b24` T893 截图自检收口：展开箭头改矢量三角、修截图夹具并入库 20 张 1280 与手机横屏验收图
- `4bca57707` T893 定稿交付单与 t893_shots.gd.uid（可合并）
- `651a0fe1d` T893 合入 luiluu/t892（7f04282e2）：保留两边改动，文案与折算以 T892 为准
- `42147d3fb` T893 合入 luiluu/t886（40fc77695）
- `b1924bc4e` WIP: T893 第四步技能面板整块重排样板（超震声波／绿光普照／阴阳五雷）
- `29249a14a` T893 第四步：全库技能面板重排去大白话、点击状态说明弹窗与 19 招抗性纠偏
- `fa0054774` T893 合入 luiluu/t897（c69252f33）：保留两边改动，双轴分档数据与查询接口以 T897 为准
- `94365f7a0` T893 合入 luiluu/t884 交付头（3fa7607cd）：保留两边归并例外并重生成 skill_groups.json
- `18d759123` T893 合入 luiluu/t886 定稿头（6bc652803）：保留两边改动（skin_list 兼顾角标与 tail 双色，极限短句以 T893 为准）
- `4938d3224` T893 接齐 D516 六处 UI 与双组筛选、收清复核 P1-1/P2-1/P2-5/P3-3/P3-4/P3-5 并入库 16 张验收图
- `04161695d` T893 合入 luiluu/t897 最终交付头（84c4b4a96）：保留两边改动（scope_overrides 与 P2-5 新短解释，及 T897 五处战斗判定与二轮通用规矩）
- `a865646a6` T893 第四步与复核收口交付单定稿（可合并）
- `88d566300` T893 合入 main（9208882cd dev.1097）：按复核第五节解冲突（先 XStatText.show 再扫状态与折行，保留 tp_gain 与 fold_r）
- `da6389b3d` T893 合入 luiluu/t892 返修头（2d836edff）：保留两边发行空壳特例登记
- `55bd3e460` T893 返修(1/4)：修复弹窗长按连发误放(P1-2)、拦截杂键与右键取消(P3-2/P3-3)、用途字留宽(P3-4)与真战斗专项(P2-5)
- `d16e9adfb` T893 返修(2/4)：状态弹窗同族优先匹配(P2-1)、优先本招回合(P2-2)、别名可点(P3-1)与实读去系数/去硬编码(P3-5)
- `97fe1240d` T893 返修(3/4)：去截断(P1-1)、统一倍率与段数写法、复制版与再释放改名、单体＋全体符文定案及 T892 复核小改
- `6e86310b1` T893 返修(4/4)：补全弹窗左键拦截、四份 card_cast 范围修复、入库导出脚本、重导1336招表与22张双端实机图
- `93c8f4791` T893 返修收尾：补齐寒/焰/电重复属性词剥离、汉字数字半角空格与最终1336招表重导
- `ad1de9a40` T893 增量核查返修与 T892 小改交付单定稿（可合并）
- `e0c726450` T893 合入 main（542b04f79 dev.1098）：保留 T897 双轴用途判定与 T887 护盾极限效果及发行空壳特例
- `61b0e1800` T893 交付单更新（补合 main 542b04f79 与四场回归实数）
- `5fceb63b9` T893 文字再收一轮：按五条规则统一伤害/附加/资源名/空格、49招实打核对、硬校验0违规与16张双端图
- （本提交）T893 交付单更新（文字再收一轮收口与验证实数）
