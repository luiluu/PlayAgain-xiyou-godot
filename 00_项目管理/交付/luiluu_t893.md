# 交付：luiluu/t893

- 车道／工作者：T893 技能类别做成完整系统（小A，gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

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

- 下一步：由 cc 核查本分支代码与截图，随 T884／T886 整套归合批并由总装合批统一跑云端选测；全员重量时重点复看 A 类 12 招与方案 B 253 条增伤技能号。
- 用户试玩说明：在启封档打开技能页、战斗选招、人物图鉴或遗忘页即可看到七类技能的淡色几何角标与类别筛选条，点选说明卡技能名下方的类别标签条可展开一句简短说明；西游档界面和文案不变。
- 需要用户决定：角标形状与淡色均集中在 `modes/xiyou/tianqi_data/skill_categories.json` 与 `modes/xiyou/core/tianqi_skill_category.gd` 一处，角标小样 `03_再刷重制_Godot/04_验证/T893_技能类别/角标小样.png` 与实机 20 张验收图可供 Kyo 复看，若要调整只改一处即可。

## 合并与冲突处理记录

1. **合并 `luiluu/t886`（`23179a224` → 提交 `a27b19d61`，定稿 `3ca52af59` → 提交 `c5d396559`）**：
   - `03_再刷重制_Godot/04_验证/T869_技能归并/分类表.md`、`skill_groups.json`：重跑 `天启篇技能归并生成.py` 保留两边改动；定稿合并无新增冲突。
2. **合并 `github/main`（`0eb78b6bf` → 提交 `0718a6980`）**：冲突 2 处，两边都留：
   - `03_再刷重制_Godot/04_验证/T869_技能归并/分类表.md`：`0eb78b6bf`（T862）在 `skill_groups.json` 新增玛莎 `4893 风旋术*秘` 与爱莉 `7303 万古青天一株莲`，与本分支 A 类 12 招改类在头部汇总行冲突。解法：重跑 `python3 03_再刷重制_Godot/03_转换工具/天启篇技能归并生成.py` 重生成，两边改动完整保留（727 招、1052 主动号：普攻 3，爆发 172，大招 103，常规·全体 81，常规·多段或随机 107，常规·单体 105，治疗 34，复活 25，功能 97）。
   - `03_再刷重制_Godot/07_开发环境/发行空壳特例.json`：`"已确认空值安全"` 段首冲突（本分支来自 T886 的 `XTianqiSkillText.log_prefix` / `change_rows`，`0eb78b6bf` 新增的 `XTianqiSkills.desc_lines`）。解法：两条都保留，合并后 `发行空壳.py check` 0 错。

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
| `XSkinList.fit_text` / `XSkinSkillPage._row` | `fit_text` 53 处（`git grep 'XSkinList\.fit_text('`）；`_row` 本文件 1 处 | 调用方 54 处逐处结论：`fit_text` 与 `sub_spans` 新增可选 `badge_cat` 渲染仅当 span 带 `badge_cat` 时生效，不带该键的原调用全部原样；技能页与遗忘页已实测并通过截图核查 |

## 验证

- **没跑云端**：按派单「整套归合批」，由总装合批（T884＋T886＋T893）统一跑云端选测。
- **静态检查与数据校验**（跑在最新头 `0de696b24`）：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1600 个 `.gd`，0 个问题
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：136 个脚本，1486 个函数都有，退出码 0
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇技能归并生成.py --check`：退出码 0
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（含 `skill_categories.json` 规则自检通过）
  - 旧类别名全文扫描（`modes/xiyou/tianqi_data/*.json` 与 `modes/xiyou/**/*.gd`）：启封玩家可见文本中旧类别名（常规技／常规招／爆发技／爆发招／大招／功能技／功能招／终极技／必杀技／余势／终式／这招／此招／本招）为 **0 处**（仅剩 `core/rimuru.gd:1875` 西游档专属文案按口径不动，以及内部规则键／注释）。
- **Godot 专项与直接相关测试**（`--headless --audio-driver Dummy -s res://tests/test_main_loop.gd`）：
  - `xiyou_tianqi_skill_category.tscn`（`0de696b24`）：**34/34**
  - `xiyou_help_card_sections.tscn`（`0de696b24`）：**35/35**
  - `xiyou_tianqi_skill_text.tscn`（`0de696b24`）：**78/78**
  - `xiyou_ui_skin_card_p.tscn`（`b7c2333f1`）：**105/105**
  - `xiyou_ui_skin_battle.tscn`（`2120a7267`）：**69/69**（已在干净 `main` `0eb78b6bf` 单跑复现相同 142 失败，确认非本单引入，根因为缺 `TestEnv.isolate` 读入本机 `codexBattleAutoDefault=true`）
  - `xiyou_tianqi_skill_peak.tscn`（`435f43da8`，固定 `orb_seed = 884002`）：连跑 **20/20 次** `free_tp` 全部通过（均为 `{"0":50.0,"1":50.0,"6":53.0,"10":55.0,"13":56.0}`，总分 84/85，仅余 T884 的 `dot_real_tick`）
  - （前期 `c9a8718ea` / `573e8a00d` 跑过：`xiyou_tianqi_runewords.tscn` 46/46、`xiyou_tianqi_runeword_sigs.tscn` 48/48、`xiyou_tianqi_skill_level.tscn` 57/57、`xiyou_tianqi_skill_affix.tscn` 96/96）
- **1280×720 与手机横屏（2340×1080 触屏）20 张实机截图验收**（`tests/t893_shots.tscn`，图存于 `03_再刷重制_Godot/04_验证/T893_技能类别/`）：
  - 1280：`1280_1_basic.jpg`（普攻 171 伏黑甚尔 游云）、`1280_2_fanji_tip.jpg`（凡技＋短解释展开）、`1280_3_xuanji_filter.jpg`（玄技筛选＋13 级极限·绿光普照）、`1280_4_tianji_longest.jpg`（天技＋最长标签行＋短解释展开）、`1280_5_heal.jpg`（治疗省伤害/元素）、`1280_6_revive.jpg`（复活省伤害/元素）、`1280_7_support.jpg`（辅助＋12 招多技能列表）、`1280_8_allelem.jpg`（全元素 惠惠真·爆裂魔法）、`1280_9_battle.jpg`（战斗选招角标＋详情卡）、`1280_10_book.jpg`（人物图鉴技能详情）。
  - 手机横屏：`phone_1_basic.jpg` ～ `phone_10_book.jpg`（同上 10 场景）。
  - 首轮逐张目检后当场返修重截 4 处：展开短解释收起箭头 `▴` 缩成小点→改为矢量三角绘制（`skin_card.gd`）；`1_basic` 181 芙空未入队空白→改用 171 伏黑甚尔 10216 游云等 3 招真普攻；`3_xuanji_filter` `T.learn` 清组致未出 13 级→修正为 10+3=13 级显示「极限·绿光普照」；`9_battle` 切至「魔法」并收起指令环、排布无重叠。复检 20 张全部清晰、角标不糊、无截断无重叠无同屏重复。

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
- （本提交）T893 定稿交付单与 t893_shots.gd.uid（可合并）
