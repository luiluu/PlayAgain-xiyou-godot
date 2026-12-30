# 交付：luiluu/t1004

- 车道／工作者：小A（gemini-4-neon＋high，P8）
- 状态：可合并

（从 T999 定稿 `2c6233ef9` 切出；只管启封四骑士战的战争援军·灯芯与饥荒小怪·塌团像素图集接入，西游档零改动。）

## 做法

1. **两张 18 动作图集经导出脚本入仓（逐像素一致、像素零修改）**：
   - 更新 `03_再刷重制_Godot/03_转换工具/天启四骑士美术导出.py`，新增两张 1152×768（9×6，128×128/格，朝右，脚底 y=127）图集导出与 RGBA 逐像素校验（私密设计仓定稿源文件位于「四骑士／援军与小怪站姿／灯芯与塌团完整动作」，只读不入游戏仓）：
     - 灯芯 18 动作图集 → `03_再刷重制_Godot/01_Godot工程/content/tianqi/horsemen/Tianqi_Horsemen_War_Wick.png`
     - 塌团 18 动作图集 → `03_再刷重制_Godot/01_Godot工程/content/tianqi/horsemen/Tianqi_Horsemen_Famine_Dough.png`
   - 导出校验 13/13 张 RGBA 逐像素完全一致，已跑 `godot --headless --audio-driver Dummy --import` 生成 `.import`。

2. **沿用 T999 `dress_minion` 体系接入显示与基础外观**：
   - `modes/xiyou/appearances.json` 新增 `sv_enemies/Tianqi_Horsemen_War_Wick` 与 `sv_enemies/Tianqi_Horsemen_Famine_Dough`，均带 `{"kind": "mv_sheet", "facingRight": true, "nativePixels": true, "holdDead": true, "autoBounds": true}`：原生 1:1 像素、朝右不翻转（在敌方左侧正朝向右侧玩家）、自动量取可见宽高与倒地宽及行动条头像裁框、倒地停末帧。
   - `XTianqiHorsemenArt` 新增 `WAR_WICK`、`FAMINE_DOUGH` 常量与 `MINION_BATTLERS` 映射表（统一服务混子 A／B／C、战争 `war`、饥荒 `famine`），`preload_paths` 补入战争灯芯（共 2 张）与饥荒塌团（共 6 张）。
   - `XTianqiHorsemen._add_rec` 末尾调用 `XTianqiHorsemenArt.dress_minion(rec, line)`，换掉原借用的毛球（`shell_enemy.add = 2`，`FenSeyyg`）；保留小血条（不加 `<Hide HP Gauge>`）、自适应地面影子（倒地拉宽，且透明度跟随身体 `modulate.a`）、紧凑名牌与血条（`MINION_NAMEPLATE_DROP = 23`、`MINION_HP_TOP = 30`）、点选范围与 `ENABLED = false` 一键回退。
   - 同步修复 `XTianqiHorsemenArt.update_sprite` 中 `name.begins_with(FAMINE)` 未区分骑士本体与小怪的隐患，加 `is_knight` 守卫，确保塌团不会被误判为做题家阶段切换或挂上法宝层。

3. **动作配对与做题家吞食演出联调**：
   - 灯芯：`SKILL_MOTIONS["add_attack"] = "thrust"`（普攻走 S06 火尖刺击）；受击 S04 `damage`、濒死 S14 `dying`、异常 S15、睡眠 S16、倒地 S17 `dead` 停末帧；再次召唤 `appear()` 恢复 `walk`。招式、数值、名字不变。
   - 塌团：
     - `XTianqiHorsemen._devour` 给吞食产生的既有 `regen` 与 `collapse` 日志追加只读演出标记 `horsemen_devour = true` 与 `devourer = f.knight`（不增删日志条数、不耗随机数、不改数值，同种子战斗结果与改前逐项一致）。
     - `XBattleScene._play` 在做题家 `action` 开演时预检紧跟的 `horsemen_devour` 日志，令被吞塌团先播 S05 `evade` 后缩（0/1/2 三帧完整播出）；第 12 帧做题家起手出招、第 17 帧结算吞食扣血，若致死则紧接调用 `XBattlerSprite.devour_vanish(toward)`，在 S05 末帧朝做题家方向轻拢并 12 帧淡出至不可见（地面影子同步淡出），与做题家 18 帧招式动作同步收尾，吞完彻底消失（不进 S17 躺尸）；随后「饿：又召来一只小怪」触发 `appear()` 切回 `walk` 淡入新塌团。
     - 塌团被我方正常攻击时，受击 S04 `damage`、濒死 S14 `dying`、击倒走普通 `collapse()` 播 S17 `dead` 停末帧（两只闭眼留在摊平面团上）且脚底影子拉宽。
   - `XBattlerSprite.appear()` 放宽至 `motion != "walk"` 均复位为 `"walk"`，避免被吞消失（`evade`）或倒地（`dead`）后重召淡入残帧。

4. **开场生存战小怪核查结论（本次不换）**：
   - **战争线开场生存战（`horsemen.json` `survival.add_enemy = 31`）**：
     - 对应 `Enemies.json` 第 **31** 号：**火焰哥布林**（`battlerName = "hygbl"`，`battlerHue = 0`，单张静态图 `sv_enemies` 下的 `hygbl`，尺寸 **86×92** px，非 18 动作侧视图；原属 6 层火焰哥布林，战中名字覆写为「兵临的援军」）。
     - 外观：暗红／橙红皮肤、尖耳黄牙红眼的赤膊像素哥布林，腰围灰褐色破布，双拳微握，面向右侧。
   - **饥荒线开场生存战（`horsemen.json` `survival.add_enemy_famine = 514`）**：
     - 对应 `Enemies.json` 第 **514** 号：**伐木哥布林**（`battlerName = "FaMu2"`，`battlerHue = 0`，单张静态图 `sv_enemies` 下的 `FaMu2`，尺寸 **118×108** px，非 18 动作侧视图；原属 3 层伐木场伐木哥布林，战中名字覆写为「饿出来的小怪」）。
     - 外观：绿皮尖耳红眼的像素哥布林，身穿系绳腰带的棕色粗布长袍，左手高举一把大灰刃木柄伐木斧，面向右侧。
   - 两者仍走 `XTianqiHorsemen._survival_add_rec`，本次未换，`is_animated_battler` 为 `false`。

5. **满员布局实测与坐标微调（已同步 `xiyou_t997_horsemen_layout.gd`）**：
   - 实景量测（灯芯可见宽 44×高 91、名牌宽 124；塌团可见宽 67×高 63、名牌宽 142；紧凑血条顶 y=30）：原坐标下，塌团 A 与三阶待机右法宝零间隙且名牌擦做题家身体、塌团 B 名牌与图标擦做题家头顶且血条压三阶 `spell` 左剑、塌团 C 血条压行动条占位顶 2px；灯芯 D 名牌／血条压莉co 身体、相邻灯芯名牌互擦身体。
   - 在确保生存战 31（缩放后宽 103）／514（缩放后宽 120）仍稳在 `BOSS_RIGHT`（404+6）内的前提下，仅微调小怪坐标（骑士本体坐标不动）：
     - **饥荒 `layout.famine.adds`**（相对 T999 `[[344, 426], [134, 266], [134, 585]]`）：
       - 塌团 A：`[344, 426]` → **`[349, 418]`**（`Δx = +5, Δy = -8`；距三阶待机右法宝净空 4.5 px、距做题家身体右缘 2.5 px、血条距做题家图标 6 px；生存战 514 右缘 409.1 ≤ 410）
       - 塌团 B：`[134, 266]` → **`[134, 250]`**（`Δx = 0, Δy = -16`；距做题家头顶 11 px、距二／三阶常规动作左法宝 ≥ 16 px、身体顶 187 稳在屏内）
       - 塌团 C：`[134, 585]` → **`[134, 577]`**（`Δx = 0, Δy = -8`；距做题家名牌底 29 px、血条底 610 距行动条占区顶 616 留 6 px）
       - 结果：饥荒满员（含一／二／三阶）全员身体、名牌、血条、状态图标、法宝层与行动条 **0 互盖**。
     - **战争 `layout.war.adds`**（相对 T997 `[[352, 448], [286, 374], [286, 522], [220, 300], [220, 596]]`，保持等距对称 V 阵 Δx = 86）：
       - 灯芯 A：`[352, 448]` → **`[358, 448]`**（`Δx = +6, Δy = 0`；生存战 31 右缘 409.4 ≤ 410）
       - 灯芯 B：`[286, 374]` → **`[272, 374]`**（`Δx = -14, Δy = 0`）
       - 灯芯 C：`[286, 522]` → **`[272, 522]`**（`Δx = -14, Δy = 0`）
       - 灯芯 D：`[220, 300]` → **`[186, 248]`**（`Δx = -34, Δy = -52`；血条底 281 位于莉co 头顶 282 之上）
       - 灯芯 E：`[220, 596]` → **`[186, 598]`**（`Δx = -34, Δy = +2`；身体顶 507 位于莉co 名牌底 501 之下，血条底 631 距行动条小圆顶 641 留 10 px）
       - 结果：战争满员全员身体／名牌／血条 **0 互盖**，名牌／血条／状态图标之间 **0 互盖**。

6. **清理旧占位说明与更新文档**：
   - 更新 `content/tianqi/horsemen/README.md`，登记灯芯与塌团成品图规格及用途，并注明生存战 31／514 不走本表。
   - 更新 `modes/xiyou/tianqi_data/horsemen.json` 的 `shell_enemy._note` 与 `minions._note`、以及 `tianqi_horsemen.gd`、`tianqi_horsemen_art.gd`、`battler_sprite.gd` 中“尚为占位／仅混子三小弟”的过时注释；替换 `xiyou_tianqi_horsemen_art.gd` 中旧 `war_add_placeholder` 用例为灯芯／塌团接入与生存战保留校验。

7. **实机截图与待机动图（树外，不入公开仓，全部已逐张肉眼复核）**：
   - 存放于树外 `/Users/kyo/orca/workspaces/t1004_交接/`（共 16 张 PNG + 2 段真实速度 GIF，均无伤害数字遮挡）：
     - 满员 1280×720 与 20:9（2400×1080）：`01_满员_战争_莉co_1280x720.png`、`01_满员_战争_莉co_20x9.png`、`02_满员_饥荒_做题家三阶_1280x720.png`、`02_满员_饥荒_做题家三阶_20x9.png`
     - 做题家吞食过程连拍 4 张：`03_做题家吞食_1_吞前满员待机.png`、`03_做题家吞食_2_S05后缩与做题家起手.png`、`03_做题家吞食_3_对上动作收拢淡出.png`、`03_做题家吞食_4_吞完消失.png`
     - 灯芯四动作：`04_灯芯_01_出招S06.png`、`04_灯芯_02_受击S04.png`、`04_灯芯_03_濒死S14.png`、`04_灯芯_04_倒地S17.png`
     - 塌团四动作：`05_塌团_01_出招后缩S05.png`、`05_塌团_02_受击S04.png`、`05_塌团_03_濒死S14.png`、`05_塌团_04_倒地S17.png`
     - 真实速度待机动图（220×220，10 fps = 100ms/格，`[0, 1, 2, 1]` 4 帧循环）：`动图_01_灯芯_待机_真实速度.gif`、`动图_02_塌团_待机_真实速度.gif`

## 变更记录草稿

## 2026-12-30 【小A·未经审查】T1004 战争援军灯芯与饥荒小怪塌团 18 动作图集接入（dev.待定）

- 依据 D574，经 `天启四骑士美术导出.py` 导出战争援军·灯芯（`Tianqi_Horsemen_War_Wick.png`）与饥荒小怪·塌团（`Tianqi_Horsemen_Famine_Dough.png`）两张 1152×768（128×128/格）18 动作像素图集至 `content/tianqi/horsemen/`，RGBA 逐像素校验 13/13 一致，开场生存战小怪（31 火焰哥布林／514 伐木哥布林）按口径保持不变。
- 沿用 T999 `dress_minion` 体系接入两只小怪的原生 1:1 像素、朝右不翻转、脚底自适应影子、紧凑名牌小血条、行动条头像与点选范围，修复 `update_sprite` 按骑士本体守卫阶段换图；灯芯普攻走 S06 `thrust`、受击 S04、濒死 S14、倒地 S17 停末帧；塌团被做题家吞食前先播 S05 `evade` 后缩，对上做题家动作节拍后吞完收拢淡出消失（不躺尸），被玩家正常击倒仍走 S17 停末帧。
- 微调战争 5 只灯芯与饥荒 3 只塌团的满员坐标（兼顾生存战 `BOSS_RIGHT` 约束），实现满员零互盖且不压做题家二／三阶法宝层；清理旧占位说明并更新 `content/tianqi/horsemen/README.md`。
- 更新专项 `xiyou_tianqi_horsemen_art`（202/202，含 S05 先于吞食、吞完消失、倒地停末帧与同种子开关对比一致）与 `xiyou_t997_horsemen_layout`（77/77），去掉修改反证必红；发行空壳与 `content/tianqi/*` DENY 排除校验通过，西游档零改动。
- 玩家可见：启封四骑士战里，莉co 召出的援军换上「灯芯」像素小人与火尖刺击动作，做题家身旁的小怪换上「塌团」并在被吞食前瑟缩后缩、吞完消失。

## 交接板

- 下一步：无
- 用户试玩说明：启封四骑士战里，莉co 召出的援军换成「灯芯」（普攻火尖刺击），做题家身旁的小怪换成「塌团」（被吞食前会瑟缩后缩、对上做题家动作后被吞消失，被我方打倒则摊平倒地）
- 需要用户决定：无

## 进度账

- 无

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

计数命令：`git grep -nE '[^[:alnum:]_]函数名[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd' | grep -v 'func 函数名('`。

| 函数／开关 | 调用方 N 处 | 逐处结论 |
| --- | --- | --- |
| `XTianqiHorsemenArt.dress_minion` | 2 处（`tianqi_horsemen.gd` `_minion_rec`、`_add_rec`） | 经 `MINION_BATTLERS` 统一支持混子 A／B／C、战争 `war`、饥荒 `famine`；其他线与关开关时速返不改记录 |
| `XTianqiHorsemenArt.minion_battler_for` | 2 处（`tianqi_horsemen_art.gd` 内部） | 查询表由 `PLAGUE_MINIONS` 扩至 `MINION_BATTLERS`，原有 A／B／C 映射不变 |
| `XTianqiHorsemenArt.preload_paths` | 2 处（`tianqi_horsemen_art.gd`、`xiyou_tianqi_horsemen_art.gd`） | `war` 补入 `WAR_WICK`（共 2 张），`famine` 补入 `FAMINE_DOUGH`（共 6 张），仅预载缓存 |
| `XTianqiHorsemenArt.update_sprite`／`_sync_ground_shadow` | 20 处（`battler_sprite.gd` 2、`tianqi_horsemen_art.gd` 1、测试 17） | `death`/`famine` 骑士专属分支补 `is_knight` 守卫防止塌团误切做题家图集；地面影子透明度跟随 `sprite.modulate.a`，正常与 `hold_dead` 均为 1.0 不受影响，吞食淡出时同步隐藏 |
| `XTianqiHorsemen._add_rec`／`_devour` | 2 处（`tianqi_horsemen.gd`、`xiyou_tianqi_main_sub.gd`）／1 处（`tianqi_horsemen.gd`） | `_add_rec` 调 `dress_minion(rec, line)`（`death` 线不命中保持原样）；`_devour` 仅在既有 `regen`/`collapse` 字典打上 `horsemen_devour`/`devourer` 演出标记，不增删日志、不改数值 |
| `XBattlerSprite.devour_vanish`（新增） | 1 处（`battle_scene.gd` `_play` 的 `collapse` 分支） | 仅在 `horsemen_devour && XTianqiHorsemenArt.is_animated_minion` 成立时调用；西游档与普通敌人永不进入 |
| `XBattlerSprite.appear` | 5 处（`battle_scene.gd` 1、测试 4） | 仅对 `sv && look.hold_dead && motion != "walk"` 重置为 `"walk"`，覆盖倒地与被吞消失后重召；普通敌人与角色 `hold_dead == false`，行为不变 |
| `XBattleScene._play` | 147 处（同名含别类，本类主循环 6 处及测试） | 调用方 147 处逐处结论：`action` 仅在紧随 `regen` 带 `horsemen_devour` 且目标为 `is_animated_minion` 时触发 S05 后缩并对齐节拍；`collapse` 同守卫走 `devour_vanish`；西游档、生存战与其余敌人零影响 |

## 验证

- 云端：没跑云端（留给合批；本次新增 `content/tianqi/horsemen/*.png` 并动到 `battle_scene.gd`/`battler_sprite.gd`，按公共规矩 v1.13 整套回归留给合批）。
- 本机单槽专项与四骑士相关（7 场全绿）：
  - `xiyou_tianqi_horsemen_art`：**202/202**（含灯芯／塌团尺寸与 54 格、朝右原生像素、灯芯 S06 出招／S04 受击／S14 濒死／S17 停末帧、塌团两口吞食 S05 严先于扣血与吞完消失、非吞食击倒 S17 停末帧、生存战 31／514 不变、四线同种子开关对比逐项一致、西游零改动）
  - `xiyou_t997_horsemen_layout`：**77/77**（含饥荒 A／B／C 与战争满员零互盖、二／三阶法宝层距 B ≥ 6 px、三阶待机右法宝不压 A、全模式生存战 `BOSS_RIGHT` 与点选全中、同种子站位无关）
  - `xiyou_tianqi_horsemen`：**96/96**
  - `xiyou_tianqi_horsemen_battle`：**155/155**
  - `xiyou_tianqi_war`：**97/97**
  - `xiyou_tianqi_famine`：**96/96**
  - `xiyou_tianqi_main_sub`：**55/55**
- 去掉修改必红反证（实跑后已还原）：
  - 去掉 `_add_rec` 的 `dress_minion` 与 `_play` 的 S05 后缩 → `xiyou_tianqi_horsemen_art` 红 **29 项**（173/202，命中 `app_wick`、`app_dough`、`played_add_attack`、`dough_s05_before_devour_bite1`、`dough_devour_s05_then_vanish` 等）；
  - 还原旧战争坐标 → `xiyou_t997_horsemen_layout` 红 **2 项**（75/77，命中 `war_full_no_overlap` 与 `famine_p3_idle_treasure_clear_a`）。
- 导出与静态／发行校验：
  - `天启四骑士美术导出.py`：13/13 RGBA 逐像素核对一致，目录共 14 张 PNG。
  - `语法检查.py`：1821 个 `.gd`，0 个问题。
  - `天启篇数据校验.py`：全部通过（无 `参数.json` 对照跳过）。
  - `发行空壳.py check`：166 个脚本、1835 个函数全部通过。
  - `测试导出过滤.py` 通过、`测试发行空壳.py` 34/34 通过、`测试发行预设排除检查.py` 23/23 通过、`发行内容审计.denied` 14/14 命中 `content/tianqi/*` 不进西游包。

## 本分支提交

- 继承 T999 定稿 `2c6233ef9`
- （本次交付提交见 git log）T1004 战争援军灯芯与饥荒小怪塌团 18 动作图集接入
