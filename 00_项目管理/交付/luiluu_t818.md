# 交付：luiluu/t818

- 车道／工作者：T818 启封美术盘点与接入／小A（ag，Gemini 4 Neon High）
- 状态：可合并

## 盘点表（进度账 v1.6 缺口表 #1、#3、#4，部件 15）

查重结论：`git log` 与 `content/` 核实，此前仅 `dev.480` 接过四骑士 4 张全身立绘（`content/tianqi/knight_*.png`，选线竖卡）与 `dev.445`/标题接入过启动动画 `tianqi_intro_v8.ogv` 和标题睁眼程序占位帧（`content/title/` 下 `eye_0.png`～`eye_6.png`）；四骑士战斗图与拆件、天启之眼五层拆分、羔羊正式图均无人接过。

| 缺口项 | 子项 | 源目录现状（`新美术/Tianqi*_v1` 或私密仓） | 游戏 `content/` 现状（本单前 → 本单后） | 定稿状态与去向 |
| --- | --- | --- | --- | --- |
| 1. 四骑士立绘 | T13 勇者／T14 饥荒三阶／T15 莉co 洛丽塔／T16 混子大盾 v2 | 4 张透明母版 1024×1536 均在源目录（最新造型，含莉co 粉紫洛丽塔 T15 v1） | 已进 `content/tianqi/knight_{death,famine,war,plague}.png`（512×768），`XTianqiLineCards` 通关露立绘、未通关显剪影 → 本单实机复核正常，未改动 | 源索引记「待看稿」，需 Kyo 确认立绘是否定稿（注：旧账「缺莉co定稿」已过时） |
| 1. 四骑士战斗图与拆件 | 战争骑士·莉co（T11） | `TianqiWar_v1/source/` 内 `T11_war_knight_battle_v3_1024.png`（1024×1024 绿底），**Kyo 已确认定稿** | 原借 `shell_enemy.knight=71` 占位 → **本单已抠底导出并接入** `content/tianqi/horsemen/Tianqi_Horsemen_War.png`（512×472，`scale: 0.5`） | **已定稿并接入**；若要人形骨骼拆件另需补画 |
| 1. 四骑士战斗图与拆件 | 饥荒骑士·小镇做题家 三阶悟道（T10 v4） | `TianqiFamine_v1/source/` 内 `T10_famine_stage3_boss_v4_1024.png`（1024×1024 品红底），**Kyo 已确认定稿**，本体与三法宝留空待拆件 | 原借 71 占位 → **本单已抠底并按七首之龙同画布原位格式拆 4 层接入**：`Tianqi_Horsemen_Famine.png`＋`_sword`＋`_dagger`＋`_book`（均 512×472，`scale: 0.5, hideShadow: true`），36 层三阶悟道浮现并独立悬浮 | **已定稿并拆件接入**；1～2 阶待定稿前暂复用本体 |
| 1. 四骑士战斗图与拆件 | 饥荒骑士 一阶绿衣／二阶黑衣（T10） | `TianqiFamine_v1/source/` 内 `T10_famine_stage1_battle_v1_source.png`、`T10_famine_stage2_battle_v1_source.png`（1254×1254 品红底） | 无 → 未接入（暂复用三阶本体、藏三法宝） | **待看稿**，列入清单交问 Kyo |
| 1. 四骑士战斗图与拆件 | 死亡骑士·勇者（T9） | `TianqiDeath_v1/source/` 内 `T9_death_knight_battle_v1_1024.png`（1024×1024 绿底） | 借 71 占位 → 维持占位 | **待看稿**（仅 T5 三视图定稿），列入清单交问 Kyo |
| 1. 四骑士战斗图与拆件 | 瘟疫骑士·混子 常态本体（T12） | `TianqiPlague_v1/source/` 内 `T12_plague_knight_battle_v2_1024.png`（1024×1024 品红底） | 借 71 占位 → 本体维持占位 | **待看稿**，列入清单交问 Kyo |
| 1. 四骑士战斗图与拆件 | 瘟疫骑士·混子「盾之真身」（T16 特效） | 概念 v2 **Kyo 已确认**；`TianqiPlague_v1/source/` 内 `T16_plague_shield_vfx_v1_1024.png`（1024×1024 透明）已产出 | 无 → **本单已导出并接入** `content/tianqi/horsemen/Tianqi_Horsemen_Plague_shield.png`（512×512），36 层 2 阶起开盾显、碎盾隐、恢复重现 | **已确认概念并接入特效层** |
| 1. 四骑士战斗图与拆件 | 混子小弟 A／B／C（`horsemen.json` `minions`） | `新美术/` 中完全无图 | 借 `shell_enemy.add=2` 占位 → 维持占位 | **缺图**，列入清单交问 Kyo |
| 3. 天启之眼拆分 | O8 五层拆分（巩膜／虹膜／竖瞳／上眼睑／下眼睑） | `TianqiIntro_v1/source/` 内 `O8_apocalypse_eye_option_A_1024.png`（仅黑底静态合图，总索引列「待制作五层」） | `content/intro/tianqi_intro_v8.ogv`（定稿）；`content/title/` 下 `eye_0.png`～`eye_6.png`（307×297 程序算法占位；`XTianqiTitle` 发行共用，西游零改动未动） | **无拆分定稿，未自画**，列入清单交问 Kyo |
| 4. 羔羊正式图 | T031 羔羊正式图 | 私密仓 `重制设定/美术概念/羔羊_v0/` 仅 3 张暗紫底概念图（1024×1536），Kyo 11-16「先存下、先不管；用途与方向未定」 | 无资源、代码中无实体与接入位 | **未定稿，未自画**，列入清单交问 Kyo |

## 缺图／待确认清单（转交问 Kyo，本单未自画）

| 序号 | 素材项 | 建议规格／尺寸 | 给谁用 | 当前缺口／需 Kyo 定什么 |
| --- | --- | --- | --- | --- |
| 1 | 死亡骑士·勇者 战斗站姿（T9 v1） | 1024×1024 绿底母版 → 512×472 透明 2× 图 | 36 层／35 层／生存战死亡骑士 Boss | 已有 `T9_death_knight_battle_v1_1024.png` 待看稿，请确认定稿或给修改意见 |
| 2 | 瘟疫骑士·混子 常态战斗站姿（T12 v2） | 1024×1024 品红底母版 → 512×472 透明 2× 图 | 36 层／35 层／生存战瘟疫骑士 Boss | 已有 `T12_plague_knight_battle_v2_1024.png` 待看稿，请确认定稿或给修改意见 |
| 3 | 饥荒骑士 一阶绿衣／二阶黑衣战斗站姿（T10） | 1024×1024 品红底母版 → 512×472 透明 2× 图 | 36 层饥荒 1～2 阶外观切换 | 已有 `T10_famine_stage1_battle_v1_source.png` 与 `T10_famine_stage2_battle_v1_source.png` 待看稿，请确认定稿或明确直接沿用三阶本体 |
| 4 | 四骑士全身立绘（T13～T16） | 1024×1536 透明母版 → 512×768（已在游戏） | 选线竖卡（`XTianqiLineCards`） | 请确认现入仓 4 张立绘定稿状态（莉co 已是粉紫洛丽塔 T15 v1、混子已是大盾 T16 v2） |
| 5 | 四骑士人形骨骼动作拆件（可选） | 按规格 v0.7 12～16 件＋5 五官＋`pivots.json` | 若四骑士要做骨骼动画（而非单图＋呼吸／法宝分层） | 确认四骑士战斗表现是否走「单图＋法宝／特效分层」即可，还是要另派做完整人形骨骼拆件 |
| 6 | 混子小弟 A·板砖／B·喷嚏／C·喇叭 | 512×512 纯色底母版 → 256×256（逻辑约 96～128） | 36 层瘟疫本体战身后三只小弟 | 完全无图，确认是否排小o 补画 |
| 7 | O8 天启之眼五层拆分 | 1024×1024 同画布透明 5 层（巩膜、虹膜、竖瞳、上眼睑、下眼睑） | 标题页睁眼（替换 `content/title/` 下 `eye_0.png`～`eye_6.png` 程序占位）与／或启动动画 | 源目录仅黑底合图；确认是否仍需小o 拆 5 层（且注意标题页属发行共用资源，换图另开独立卡） |
| 8 | 羔羊正式图（T031） | 立绘 1024×1536 透明，及／或战斗图 1024×1024 透明（视用途） | 用途未定（七印祭坛揭印者／Boss／剧情立绘） | 请从 `羔羊_v0/` 三方向（01 受难羔羊／02 狮羊王权／03 启示异象）选方向并定游戏内用途与接入位 |

## 变更记录草稿

## 2026-12-16 【ag·小A·未经审查】T818 启封四骑士已定稿战斗美术与拆件接入（dev.待定）

- 依据：进度账 v1.6 缺口表 #1、#3、#4（部件 15）与 T818 派单；只管启封档，西游档零改动。
- 接入内容：
  - 新增导出脚本 `03_再刷重制_Godot/03_转换工具/天启四骑士美术导出.py`（纯 Python＋ffmpeg，确定性绿底／品红底抠图、去色溢、连通域拆件、预乘 Lanczos 缩至 2× 图）。
  - 新增成品素材 `content/tianqi/horsemen/`（6 张 PNG＋README）：战争骑士·莉co（T11 v3 定稿，`512×472`）、饥荒骑士三阶悟道 4 层同画布原位拆件（T10 v4 定稿：本体＋铜钱剑＋铜钱匕＋金书，`512×472`）、瘟疫骑士·混子「盾之真身」透明特效层（`512×512`）。
  - 新增 `modes/xiyou/core/tianqi_horsemen_art.gd`（`XTianqiHorsemenArt`，回退开关 `ENABLED := true`），接线 `tianqi_horsemen.gd`、`xdb.gd`、`battler_sprite.gd` 与 `appearances.json`：莉co／饥荒换新图（援军不换）；饥荒 36 层三阶悟道浮现三件悬浮法宝拆件并独立相位上下浮动；混子 36 层 2 阶起开盾在身前叠出半透明「盾之真身」、碎盾隐藏、恢复嘲讽重现；死亡／瘟疫本体未定稿维持借壳占位。
  - 新增专项测试 `tests/xiyou_tianqi_horsemen_art.gd`＋`.tscn`（27 项断言，含素材尺寸、外观登记、阶段／拆件／碎盾切换、开关回退与西游档零改动）。
- 验证：本机 1280×720（16:9）实机截图 5 张逐张核验通过（战争、饥荒 P1、饥荒 P3 四层拆件、瘟疫 P2 盾之真身、选线竖卡四立绘；临时脚本与临时截图已清理）；`发行空壳.py check` 通过（118 脚本 1287 函数）；`发行预设排除检查.py` 通过；`工具回归.py` 25/25 通过；本机串行（`--jobs 1`，经 `占槽.py` 排队让位总装）7 项专项全过（`xiyou_tianqi_horsemen_art` 27/27、`xiyou_tianqi_horsemen` 96/96、`xiyou_tianqi_horsemen_battle` 154/154、`xiyou_tianqi_qiyin_art` 68/68、`xiyou_tianqi_look` 59/59、`xiyou_appearance` 37/37、`xiyou_battle` 9/9）。没跑云端：圣诞补丁出包期仅改启封专属美术与最小隔离接线，已在本机通过发行空壳与 7 项核心专项。
- 玩家可见：天启篇启封档 36 层战争骑士·莉co、饥荒骑士·小镇做题家（含三阶悟道三件悬浮法宝拆件）与瘟疫骑士·混子「盾之真身」特效实装正式美术，西游档无任何变化。

## 交接板

- 下一步：
  - 将本交付单「缺图／待确认清单」交协调转问 Kyo（勇者 T9／混子 T12／饥荒一二阶／四立绘审定、混子小弟补画、O8 五层拆分与羔羊方向用途）。
- 用户试玩说明：启封档 36 层战争骑士（莉co 粉紫洛丽塔）、饥荒骑士（本体＋三阶悟道铜钱剑／铜钱匕／金书三件悬浮拆件）、瘟疫骑士 2 阶「混子之盾」半透明灵盾特效已可实机查看；西游档零改动。
- 需要用户决定：见「缺图／待确认清单」8 项（特别是待看稿审定与羔羊三方向选择）。

## 进度账

- 部件 15（美术资产）：完成度 55% → 待协调据本单接入（莉co 战斗定稿、饥荒三阶 4 层拆件、混子盾之真身特效）复核微调。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDB.img_path` | 141 处（`git grep -nE '[^[:alnum:]_]img_path[[:space:]]*\(' -- '*.gd'`） | 调用方 141 处逐处结论：仅在 `folder == "sv_enemies"` 末尾追加 `XTianqiHorsemenArt.battler_path(name)`，只匹配 `Tianqi_Horsemen_` 前缀（原版与西游所有资源名均不匹配，立即返回空串落回原逻辑）；发行空壳恒返回 `""`，141 处均零影响。 |
| `XBattlerSprite._process` | 引擎逐帧回调（非手动调用） | 仅在 `battler is XEnemy` 分支末尾追加 `XTianqiHorsemenArt.update_sprite(self)`，非 `XEnemy` 或 `horseman` 为空的普通敌人首行即 `return`；发行空壳为 `pass`，西游战斗零影响。 |
| `XTianqiHorsemen._knight_rec` | 2 处（`git grep -nE '[^[:alnum:]_]_knight_rec[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处（定义 1＋`setup` 调用 1）逐处结论：新增可选参数 `line := ""`，向后兼容；仅启封档四骑士战为已定稿线替换 `battlerName`，西游档走不到。 |
| `XTianqiHorsemen._check_phase` | 5 处（`git grep -nE '[^[:alnum:]_]_check_phase[[:space:]]*\(' -- '*.gd'`） | 调用方 5 处（定义 1＋调用 4）逐处结论：末尾追加 `XTianqiHorsemenArt.sync_fight(logic)` 只写渲染元数据，不改任何战斗数值或流程。 |
| `XTianqiHorsemen._plague_turn_start` | 2 处（`git grep -nE '[^[:alnum:]_]_plague_turn_start[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处（定义 1＋调用 1）逐处结论：末尾追加 `XTianqiHorsemenArt.sync_fight(logic)` 同步破盾／恢复嘲讽后的盾特效显隐，不改规则逻辑。 |
| `XTianqiHorsemen._shield_hit` | 4 处（`git grep -nE '[^[:alnum:]_]_shield_hit[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处（定义 1＋调用 3）逐处结论：碎盾瞬间追加 `XTianqiHorsemenArt.sync_enemy(f.knight, "plague", false, false)` 立即隐藏盾之真身，不改伤害与破盾判定。 |
| `XTianqiHorsemenArt.ENABLED`（新增开关） | 新增回退开关（默认 `true`） | 设为 `false` 时四骑士全部回退借 `shell_enemy.knight` 占位图，饥荒拆件与混子盾之真身全部隐藏；已由 `xiyou_tianqi_horsemen_art` 专项覆盖。 |

## 本分支提交

- `0a630468b` T818 启封四骑士已定稿战斗美术与拆件接入（莉co v3、饥荒三阶 4 层拆件、混子盾之真身）
