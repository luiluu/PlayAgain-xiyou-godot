# 交付：luiluu/t893

- 车道／工作者：T893 技能类别做成完整系统（小A，gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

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

- 下一步：由 cc 连同 T897（已合入本分支最终头 `84c4b4a96`）一起核查本分支第四步代码、16 张新实机验收图与复核收口项；随 T884／T886／T892／T897 整套归合批并由总装合批统一跑云端选测；全员重量时重点复看 A 类 12 招与方案 B 253 条增伤技能号。
- 用户试玩说明：在启封档打开技能页、战斗选招、人物图鉴、遗忘页或装备详情，可见去大白话后的新技能面板（两字名目对齐、熟练度已用/需要、乘好倍率）、凡玄天＋治疗/复活/辅助双组可叠加筛选条，以及带状态色细虚线的可点击状态名（点击或按 `I`／手柄 `Back`/`R3` 弹状态说明卡，战斗中不误放技能）；西游档界面与文案逐字不变。
- 需要用户决定：角标、配色、短解释集中在 `skill_categories.json`，面板重排有总开关 `XTianqiSkillCategory.PANEL_V2` 可一键回退；16 张 1280 与手机横屏实机图（含超震声波、绿光普照、多段随机、治疗玄技、复活天技、阴阳五雷＋点开阴五雷蚀、筛选两组叠用、手机最长标签折两行）存于 `03_再刷重制_Godot/04_验证/T893_技能类别/step4_shots/` 供 Kyo 复看。

## 合并与冲突处理记录

1. **合并 `luiluu/t886`（`23179a224` → `a27b19d61`；`3ca52af59` → `c5d396559`；`40fc77695` → `42147d3fb`；定稿 `6bc652803` → `18d759123`）**：
   - 前期 `分类表.md`/`skill_groups.json` 重跑归并生成器保留两边；定稿 `6bc652803` 合并冲突 3 处：`skin_list.gd` 兼留角标 `badge_cat` 与 `tail` 双色，`tianqi_skill_text.gd` 与 `tests/xiyou_tianqi_skill_text.gd` 保留第四步收短的极限句与 `PANEL_V2` 断言。
2. **合并 `github/main`（`0eb78b6bf` → `0718a6980`）**：`分类表.md` 重跑归并生成器、`发行空壳特例.json` 两边保留。
3. **合并 `luiluu/t892`（`7f04282e2` → `651a0fe1d`）**：7 处冲突全部解完保留两边改动，折算并入倍率与文案以 T892 为准。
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

- **没跑云端**：按派单「整套归合批」，由总装合批（T884＋T886＋T892＋T893＋T897）统一跑云端选测。
- **静态检查与数据校验**（跑在最终合并头 `04161695d`）：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1603 个 `.gd`，0 个问题
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：137 个脚本，1507 个函数都有，退出码 0
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `python3 03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py`：265/265 OK（退出码 0）
  - 全库 1336 主动技能面板文字自动扫描（导出表 `03_再刷重制_Godot/04_验证/T893_技能类别/全技能面板导出.tsv`）：禁用句式（`再用 N 次升级`、`折算`、`先乘`、`再按上面的`、`极限效果：`、`的概率使`、`按物防/魔防结算`）与旧大标题（`技能等级`/`基本信息`/`效果`/`伤害怎么算`）均为 **0 处**；完整核查与复核对照见 `03_再刷重制_Godot/04_验证/T893_技能类别/第四步核查清单.md`。
- **Godot 10 场回归测试**（`并行测试.py --jobs 1`，全部记在最终合并头 `04161695d` 名下，**655/655 全绿**）：
  - `xiyou_tianqi_skill_category.tscn`：**54/54**（含 T897 最终双轴＋五处战斗判定、56 招三处范围一致、1336 全库 0 禁用句式、状态点击弹窗与战斗不误放、P2-5/P3-3/P3-4/P3-5、西游隔离）
  - `xiyou_tianqi_skill_text.tscn`：**85/85**
  - `xiyou_tianqi_skill_peak.tscn`：**97/97**
  - `xiyou_tianqi_runewords.tscn`：**46/46**
  - `xiyou_tianqi_runeword_sigs.tscn`：**48/48**
  - `xiyou_help_card_sections.tscn`：**35/35**
  - `xiyou_ui_skin_battle.tscn`：**69/69**
  - `xiyou_ui_skin_card_j.tscn`：**114/114**
  - `xiyou_ui_skin_card_p.tscn`：**106/106**
  - `t892_west_diff.tscn`：**1/1**（西游档零差异对照通过）
- **1280×720 与手机横屏（2340×1080 触屏）实机截图验收**：
  - 第四步＋D516＋状态弹窗＋复核收口 16 张新图（`03_再刷重制_Godot/04_验证/T893_技能类别/step4_shots/`，1280 与手机横屏各 8 张，已逐张目检通过）：
    - `1280_s4_1_chaozhen.jpg` / `phone_s4_1_chaozhen.jpg`：超震声波（0 级 0/6 熟练、`物攻 ×4.8 ＋ 魔攻 ×4.8`；手机端验证最长标签行 P3-5 不缩字折两行）
    - `1280_s4_2_lvguang.jpg` / `phone_s4_2_lvguang.jpg`：绿光普照（12 级 10 +2、`玄技 · 全体 · 魔法 · 自然`、`附加 愤怒 30%`）
    - `1280_s4_3_random_multi.jpg` / `phone_s4_3_random_multi.jpg`：多段随机招（万剑归宗）
    - `1280_s4_4_heal.jpg` / `phone_s4_4_heal.jpg`：治疗玄技（长崎爽世 和声安抚：`玄技 · 治疗 · 全体队友`，4 个状态带细虚线可点击）
    - `1280_s4_5_revive.jpg` / `phone_s4_5_revive.jpg`：复活天技（长崎爽世 共鸣重奏：`天技 · 复活 · 全体倒下队友`，`复活 回复生命上限 30%`）
    - `1280_s4_6_yinyang.jpg` / `phone_s4_6_yinyang.jpg`：带三种状态的招（阴阳五雷：修正单抗性「魔法」、100% 不写几率、三状态带状态色细虚线）
    - `1280_s4_7_yinyang_state.jpg` / `phone_s4_7_yinyang_state.jpg`：阴阳五雷点开「阴五雷蚀」状态说明卡（实读数值/回合/不可净化，不遮挡点击行、不出安全区）
    - `1280_s4_8_dual_filter.jpg` / `phone_s4_8_dual_filter.jpg`：筛选两组叠用（同时选中「天技」＋「复活」，筛出复活天技，并展开两行新短解释无「怒气」）
  - 第三步 20 张实机图继续保留在 `03_再刷重制_Godot/04_验证/T893_技能类别/`。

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
- （本提交）T893 第四步与复核收口交付单定稿（可合并）
