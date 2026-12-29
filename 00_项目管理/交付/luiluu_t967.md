# 交付：luiluu/t967

- 车道／工作者：启封美术与战斗精灵接线／小A（gemini-4-neon-high）
- 状态：可合并

## 变更记录草稿

## 2026-12-27 【小A·天启篇·未经审查】T967 四骑士 18 动作像素战斗图集接入（dev.待定）

- 玩家可见：启封篇四骑士（死亡·勇者、战争·莉co、饥荒·小镇做题家、瘟疫·混子）全面换装 Kyo 定稿的 18 动作像素小人，支持待机、出手、受击、防御、濒死、异常、睡眠、倒地等全套动作；饥荒三阶悟道同步显现三件法宝，瘟疫二阶开盾重调灵盾位置不挡脸。
- 图集导出与清理：改写 `03_再刷重制_Godot/03_转换工具/天启四骑士美术导出.py`，从私密仓导出 5 张 1728×1152（9 列×6 行，每格 192×192，朝右，脚底 y=191）无损像素图集（`Tianqi_Horsemen_Death.png`、`Tianqi_Horsemen_War.png`、`Tianqi_Horsemen_Famine.png`、`Tianqi_Horsemen_Famine_treasures.png`、`Tianqi_Horsemen_Plague.png`）并保留 `Tianqi_Horsemen_Plague_shield.png`；删除旧单张大图与饥荒 3 件旧拆件（`_sword`／`_dagger`／`_book` 及 `.import`），更新 `content/tianqi/horsemen/README.md`。
- 动作系统与尺寸对齐：
  - `modes/xiyou/appearances.json` 与 `modes/xiyou/core/appearance.gd` 新增通用 `mv_sheet` 覆盖及 `facingRight`／`nativePixels`／`holdDead`／`autoBounds` 选项（待机与倒地可见范围加载时从图集量一次，换图不改代码），直接复用现有 9×6 动作系统切 54 格。
  - `modes/xiyou/battle/battler_sprite.gd` 接入原图朝右不翻转、最近邻 1:1 像素（不开柔边、不吃 `enemy_factor` 二次拉伸，无论 solo 与否恒 1.0 倍，和我方 99～104 px 小人比严格 1.5 倍）、真实可见身高用于光标／伤害数字／点选框／状态 overlay、`dead` 单向播完停末帧且 `collapse()` 保留倒地姿态不碎裂。
  - `modes/xiyou/core/tianqi_horsemen_art.gd`、`modes/xiyou/battle/battle_scene.gd`、`modes/xiyou/battle/sequence_player.gd`、`modes/xiyou/core/tianqi_horsemen.gd` 接入骑士 18 招式动作映射 `SKILL_MOTIONS`、受击播 `damage`、本体／影子／生存战／证道同图、做题家一二阶只显身体层（留 `FAMINE_STAGE_BATTLERS` 阶段替换位）三阶显法宝层（`show_behind_parent=true` 垫在身体层下方逐帧同步）、混子盾之真身按新尺寸重调偏移 `(76, -70)` 与缩放 `0.28`（不挡脸；三小弟仍占位）、`prepare`/`setup` 开战前预载 `preload_line`，并在 `dress_knight` 补回 `<Hide HP Gauge>` 避免受伤时脚下旧版血量数字压住骑士名字。
  - `modes/xiyou/battle/otb_bar.gd` 与 `modes/xiyou/ui/skin/skin_otb_bar.gd` 适配原生朝右与 192×192 像素侧视骑士图集，左下行动顺序条圆形头像居中不偏移翻转。
  - 西游档零变动，回退开关 `XTianqiHorsemenArt.ENABLED = false` 全量回退借壳，发行空壳守卫与 `content/tianqi/*` 排除名单照旧。

### 四骑士招式→动作映射表

| 骑士 | 招式键 | 招式名 | 类别 | 对应动作（S 编号） |
| --- | --- | --- | --- | --- |
| 死亡·勇者 | `red` | 红宝石 | 自强化蓄势 | `chant`（S02 咏唱） |
| 死亡·勇者 | `blue` | 蓝宝石 | 防御举盾 | `guard`（S03 防御） |
| 死亡·勇者 | `holy` | 圣水 | 使用道具 | `item`（S11 道具） |
| 死亡·勇者 | `follow` | 追加普攻 | 近身刺击 | `thrust`（S06 刺击） |
| 死亡·勇者 | `holy_sword` | 神圣剑 | 近身重劈 | `swing`（S07 挥击） |
| 死亡·勇者 | `doom_cast` | 影子·现在一切结束了 | 施法宣判 | `spell`（S10 施法） |
| 死亡·勇者 | `finale` | 现在一切结束了 | 终末大招 | `skill`（S09 技能） |
| 战争·莉co | `crackle` | 噼啪三响 | 投射爆竹 | `missile`（S08 投射） |
| 战争·莉co | `wave` | 焰浪轰击 | 魔法施法 | `spell`（S10 施法） |
| 战争·莉co | `bomb` | 雷火弹／雷火弹·碎甲 | 投掷投射 | `missile`（S08 投射） |
| 战争·莉co | `kindle` | 添柴加火 | 蓄力强化 | `chant`（S02 咏唱） |
| 战争·莉co | `fireworks` | 漫天烟火 | 终极大招 | `skill`（S09 技能） |
| 饥荒·做题家 | `landing` | 上岸剑法 | 近身直刺 | `thrust`（S06 刺击） |
| 饥荒·做题家 | `sea` | 题海战术 | 读册施法 | `spell`（S10 施法） |
| 饥荒·做题家 | `bankrupt` | 混招·破产一剑 | 近身挥剑 | `swing`（S07 挥击） |
| 饥荒·做题家 | `sword_rain` | 绝招·百亿剑雨 | 悟道大招 | `skill`（S09 技能） |
| 瘟疫·混子 | `bash` | 盾击 | 近身直送盾 | `thrust`（S06 刺击） |
| 瘟疫·混子 | `defy_cry` | 影子·不服来打我 | 挑衅技能 | `skill`（S09 技能） |

待机循环态（`XBattlerSprite._idle_motion` 自动切换）：待机 `walk`（S00）、防御 `guard`（S03）、受击 `damage`（S04）、回避 `evade`（S05）、濒死 `dying`（S14）、异常 `abnormal`（S15）、睡眠 `sleep`（S16）、倒地 `dead`（S17，播完停末帧）。

### 首次进战斗耗时对比（同口径：预热公共资源后首次进 36 层本体战）

| 骑士 | 换前 `prepare` (ms) | 换前进战斗 (ms) | 换后预载 `prepare` (ms) | 换后进战斗 (ms) | 进战斗差值 (ms) |
| --- | ---: | ---: | ---: | ---: | ---: |
| 死亡·勇者 | 0.01 | 137.51 | 8.55 | 142.72 | +5.21 |
| 战争·莉co | 0.00 | 123.44 | 8.79 | 125.92 | +2.48 |
| 饥荒·做题家 | 0.01 | 124.87 | 12.93 | 120.91 | -3.96 |
| 瘟疫·混子 | 0.00 | 114.91 | 11.77 | 125.20 | +10.29 |

### 实机截图验收（私密仓）

初版生成 26 张 1280×720 实机图与 5×3 连续帧拼图放私密仓 `重制设定/角色美术重制/四骑士/实机/`（四骑士各含 `01_开场站位`（含我方 4 人）、`02_出手`、`03_受击`、`04_濒死`、`05_倒地`、`06_连续帧拼图`，另含 `famine_做题家_01b_三阶站位`、`plague_混子_01b_二阶开盾`），逐张肉眼检查确认：像素最近邻脸部清晰、与我方 4 人比 1.5 倍、脚踩地面线不悬空、不挡顶部血弧与脚下名字、混子灵盾不挡脸、做题家法宝层贴合身体层后方同步切帧、左下行动条圆形头像居中清晰。

### 验证

- 本机专项与直接相关场景（串行单跑，全绿）：
  - `xiyou_tianqi_horsemen_art`：86/86
  - `xiyou_tianqi_horsemen`：96/96
  - `xiyou_tianqi_horsemen_battle`：155/155
  - `xiyou_appearance`：37/37
  - `xiyou_battle_layout`：78/78
  - `xiyou_battle_actor_size`：160/160
  - `xiyou_otb`：34/34
  - `xiyou_actor_looks`：35/35
- 非 Godot 检查：
  - `语法检查.py`：1791 个 `.gd`，0 个问题
  - `发行空壳.py check`：163 个脚本，1785 个函数全过（退出码 0）
  - `发行预设排除检查.py`：604 个脚本／场景 × 3 个发行预设全过（退出码 0）
  - `工具回归.py`：29/29 全部通过
- 云端选测：没跑云端，留给合批（`选测.py main --list` 判定整轮，按公共规矩 v1.13 与派单不推云端）。
- 旧断言检查：全仓扫描 `03_再刷重制_Godot/01_Godot工程/tests/*.gd`，仅 `xiyou_tianqi_horsemen_art.gd` 含旧图与拆件断言，已同单改写并跑过。

### 返修（cc，claude-sonnet-5-6＋medium，接手小A）

- 骑士名牌下移到脚底与影子下方（`XTianqiHorsemenArt.nameplate_drop`，西游档与发行空壳恒 0）；三只援军／小怪站位拉开，名牌不再互相盖字。
- 骑士地面影子按量出的身宽画，倒地变宽，跟着身体走；不再用 `shadowScale` 覆盖项，`battler_sprite` 的影子代码回到原样。
- 位置与大小按图集自动量（`autoBounds`），不写死这套图的像素。
- 返修后本机串行（并行 1）：`xiyou_tianqi_horsemen_art` 90/90、`xiyou_tianqi_horsemen` 96/96、`xiyou_tianqi_horsemen_battle` 155/155、`xiyou_appearance` 37/37、`xiyou_battle_layout` 78/78、`xiyou_battle_actor_size` 160/160、`xiyou_otb` 34/34、`xiyou_actor_looks` 35/35、`xiyou_sve_visual` 31/31；语法 1791 个 0 问题；发行空壳 check、发行预设排除检查通过。整套与云端没跑。
- 实机图重截：四骑士 01～05、三阶／二阶开盾、三只援军（战争、饥荒、瘟疫）。`06_连续帧拼图` 和 `对比_四骑士与老角色_4倍` 没重做（图集没换）。截图是脚本摆出来的状态，不是打出来的。

### 再收一处：顶部首领血条头像

- 启封四骑士借用旧敌人号，血条头像原来都是同一张旧脸；现在 `XBossHpBar.face_for` 从各自图集待机帧取头，与行动条圆头像共用 `XSkinOTBBar.head_rect`，换图集不改代码。别的首领与西游档照名单取图。
- 共用函数：`XBossHpBar._build`／`_refresh_all`／`_refresh_identity` 三处取头像都改走 `face_for`（非骑士结果与原来相同，`xiyou_boss_hp_bar` 146/146）；`_draw` 只对图集取的头按 85×85 画；`XSkinOTBBar` 圆头像改调 `head_rect`，算式不变（`xiyou_otb` 34/34）。
- 测试：`xiyou_tianqi_horsemen_art` 95/95（含四人头像来自本人图集、做题家三阶后仍是本人）、`horsemen` 96/96、`horsemen_battle` 155/155、`xiyou_ui_skin_battle` 69/69、`_v07` 59/59；语法 0 问题；发行空壳 check、发行预设排除检查通过。整套与云端没跑。
- 四人开场站位图已重截覆盖。

### 返修 2（小o，gpt-6.2-sol＋high）

| 核查项 | 修正与验证 |
| --- | --- |
| P1-1 | 行动条恢复普通敌人的整格画法。四骑士实际启用新图、且有待机裁框时取头像。原 64 格侧视敌人和我方原裁框照旧。用同一实机探针在 main `186e87af0`、本分支和生成的发行空壳播放智甚变身并生成行动条。三份 PNG 字节一致，站位、可见框、光标、影子、首领血条头像、翻转和受击读数一致。 |
| P2-1 | `XAppearance` 扫描待机首格时缓存取头结果。按非透明轮廓的上三分之一量头部横向范围，再加留白并约束在格内。顶部首领血条与新版行动条使用同一裁框。 |
| P2-2 | 点选框、点击中心、头顶光标和站立影子读取同一个待机可见中心偏移。倒地影子仍按倒地末格量得。换同格式图集的专项让战争骑士身体靠右，核对头部像素覆盖、脚底可点、点选框、头顶光标与影子。 |
| P2-3 | 勇者追加普攻从实际 `hit/follow` 日志开始刺击，命中时仍在刺击，回放收尾前播完三格。无命中主招在自然刷新前留足三格，覆盖宝石、影子宣判和战争骑士蓄势。战争、饥荒、瘟疫映射里的其他招均有 `action` 日志，逐招回放确认无缺漏。 |
| P3-1 | 四骑士 17 个主招由战斗逻辑选招并生成日志，四个会追加的主招还验追加命中。测试记录实际播放顺序和图集帧，按独立读取的待机头部可见像素核对裁框。做题家通过真实行动换阶段，等待自然刷新后再看头像。 |

召唤物验收：战争援军、饥荒小怪和瘟疫小弟沿用各自占位图。四骑士本体、影子、生存战、证道用本人的新图集。

#### 返修验证

- 本机专项，串行无声：`xiyou_tianqi_horsemen_art` 117/117、`xiyou_tianqi_horsemen` 96/96、`xiyou_tianqi_horsemen_battle` 155/155、`xiyou_appearance` 37/37、`xiyou_boss_hp_bar` 146/146、`xiyou_battle_layout` 78/78、`xiyou_otb` 34/34、`xiyou_battle_actor_size` 160/160、`xiyou_sve_visual` 31/31。
- 反向验证在副本把首领血条头像故意裁成左上角 4×4，专项降到 106/117。四人的头像、阶段刷新和偏右图集用例共报出 11 项裁框或两处头像一致性错误。
- 语法检查 1798 个脚本、0 个问题。
- `发行空壳.py check` 退出码 0（163 个脚本、1814 个函数），发行预设排除检查通过（604 个脚本／场景 × 3），工具快速回归 29/29。
- 没跑云端：选测判整轮，留给合批。正式发行包未实跑，本轮比对使用生成的发行空壳树。
- 首次语法检查与首轮专项短暂重叠。后续 Godot 串行运行并显式使用 Dummy 音频。
- 四张 1280×720 实机开场站位均已查看，画面由实际场景排出首回合顺序，定格在首位行动前。
  - `00_项目管理/交付截图/luiluu_t967/death_01_开场站位.png`
  - `00_项目管理/交付截图/luiluu_t967/war_01_开场站位.png`
  - `00_项目管理/交付截图/luiluu_t967/famine_01_开场站位.png`
  - `00_项目管理/交付截图/luiluu_t967/plague_01_开场站位.png`

## 交接板

- 下一步：做题家一二阶独立站姿与混子三小弟图集定稿后，分别填入 `XTianqiHorsemenArt.FAMINE_STAGE_BATTLERS` 与 `horsemen.json` 小弟外观位即可接入。
- 用户试玩说明：启封篇四骑士全部换上 18 动作像素小人，出手、受击、濒死、倒地与做题家三阶法宝／混子二阶盾之真身均实机联动。
- 需要用户决定：无

## 进度账

- 启封篇四骑士战斗美术接入：50%（T818 两骑士单张过渡） → 100%（四骑士全员 18 动作像素图集实机播放、双层法宝、盾特效重调与预载），依据 `xiyou_tianqi_horsemen_art` 86/86 与 26 张实机截图验收通过。

## 可优化（流程／工具／效率）

- 已做：在 `XTianqiHorsemenArt.dress_knight` 补回 `<Hide HP Gauge>` 修复四骑士已有顶部首领血弧时受伤脚下仍叠画旧版 26 号血量数字压住名字的问题，并将 192×192 像素侧视骑士接入左下 OTB 行动条圆形头像裁剪（均随 `XTianqiHorsemenArt.ENABLED = false` 回退）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XAppearance._from_override` | 2 处（`git grep -nE '[^[:alnum:]_]_from_override[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 仅 `appearance.gd` 自身 `for_image` 调用；新增 `mv_sheet` 与默认 false/0 的可选字段，未登记外观完全不走新分支 |
| `XBattlerSprite.setup` / `width` / `height` / `_cursor_y` / `motion_tick` / `refresh_idle` / `_apply_smooth` / `collapse` / `overlay_local_y` | `setup` 165、`width` 20、`height` 48、其余各 2～6 处（`git grep -nE '[^[:alnum:]_](width\|height\|motion_tick\|refresh_idle\|collapse)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 新分支全部严格受 `look.facing_right`／`look.native_pixels`／`look.hold_dead`／`look.visible_size` 门控（默认全为 false/0），仅四骑士 `appearances.json` 条目启用；普通敌人与全部我方角色零变化，已跑 `xiyou_appearance`、`xiyou_battle_layout`、`xiyou_battle_actor_size`、`xiyou_actor_looks` 全过 |
| `XBattleScene._make_enemy_sprite` / `_perform_damage` / `XSequencePlayer._perform_action` | `_make_enemy_sprite` 3、`_perform_damage` 3、`_perform_action` 5 处（`git grep -nE '[^[:alnum:]_](_make_enemy_sprite\|_perform_damage\|_perform_action)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 仅在 `look.native_pixels` 或 `XTianqiHorsemenArt.is_animated_knight`/`action_motion` 命中时走骑士动作路径；西游档及发行空壳恒返 false/`""`，完全落回原闪白／闪烁与缩放逻辑 |
| `XOTBBar.Icon._init` / `XSkinOTBBar.Disk.sv_sheet` | `sv_sheet` 1 处，`rg -n 'sv_sheet\(' modes/xiyou/ui/skin/skin_otb_bar.gd` | 64 格侧视敌人走原圆裁。四骑士通过已有身份与启用门控读自动裁框。其余敌人照旧整格。 |
| `XAppearance._apply_auto_bounds` / `XBossHpBar.face_for` | 1／3 处，`rg -n -e '_apply_auto_bounds\(' -e 'face_for\(' modes/xiyou` | 外观只对已登记的四骑士量图，血条建条、换目标、换身份共用头像。西游档及空壳按原首领名单取图。 |
| `XBattlerSprite.body_center_x` | 5 处，`rg -n 'body_center_x\(' modes/xiyou` | 设置与缩放光标、点选框、鼠标及触屏命中中心、站立影子各用同一读数。四骑士以外恒为 0。 |
| `XBattleScene._play` / `_show_hit` | `_show_hit` 1 处，`rg -n '_show_hit\(' modes/xiyou/battle/battle_scene.gd` | 对骑士无命中主招保留演出，对实际追加命中播刺击。原命中伤害、动画、回放数据及其他敌人时序保持原样。 |
| `XTianqiHorsemen.prepare` / `setup` | `prepare` 30 处（`git grep -nE '[^[:alnum:]_]prepare[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 仅在骑士战准备与开战时追加 `XTianqiHorsemenArt.preload_line(line)` 预载贴图缓存，不改任何规则返回值，已跑 `xiyou_tianqi_horsemen` 96/96 与 `xiyou_tianqi_horsemen_battle` 155/155 全过 |

## 本分支提交

- `b594b604c` T967 四骑士 18 动作像素图集导出与旧单张拆件清理
- `df14bef26` T967 四骑士 18 动作像素精灵播放、双层法宝、盾特效与预载接线
- `c4ef6b9b0` T967 改写 xiyou_tianqi_horsemen_art 专项并补首帧 update_sprite
- `0b8850aea` T967 实机视觉微调：混子盾位、去旧血量叠字与 OTB 圆形头像对齐
- `5f07492be` T967 返修：骑士名牌下移、自适应地面影子、图集自动量可见范围、援军站位拉开
- `5b066bb95` T967 首领血条头像：四骑士从本人图集取头
- `c1079dfb8` T967 返修 2：四骑士头像、点选坐标与追加刺击
