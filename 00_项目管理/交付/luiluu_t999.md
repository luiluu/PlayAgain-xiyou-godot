# 交付：luiluu/t999

- 车道／工作者：小A（gemini-4-neon＋high，P8）
- 状态：可合并

（从 `luiluu/t997` 提交 `0f1101218` 切出，返修 1 已无冲突并入主线 `6f9d4ba9b`；只管启封四骑士与混子三小弟美术接入，西游档零改动。）

## 做法

1. **四骑士新图重导＋全部新图入仓（逐像素一致）**：
   - 更新 `03_再刷重制_Godot/03_转换工具/天启四骑士美术导出.py`，重导勇者、莉co、做题家三阶（身体层＋法宝层）、混子 5 张 1728×1152 图集（192×192/格），新增做题家一阶身体层（`Tianqi_Horsemen_Famine_p1.png`）、二阶身体层（`Tianqi_Horsemen_Famine_p2.png`）、二阶法宝层（`Tianqi_Horsemen_Famine_p2_treasures.png`）与混子三小弟 3 张 1152×768 图集（128×128/格：`Tianqi_Horsemen_Plague_Brick.png`、`Tianqi_Horsemen_Plague_Sneeze.png`、`Tianqi_Horsemen_Plague_Horn.png`）。
   - 导出脚本新增 RGBA 解码逐像素自检（`decode_rgba`），11/11 与私密设计仓定稿逐像素一致；定稿图零像素修改。
   - 更新 `03_再刷重制_Godot/01_Godot工程/content/tianqi/horsemen/README.md`，删掉「尚未接入、继续占位」条目。

2. **做题家一二三阶身体层＋法宝层接入与阶段显示规则**：
   - `XTianqiHorsemenArt.FAMINE_STAGE_BATTLERS` 填入 `{1: FAMINE_P1, 2: FAMINE_P2, 3: FAMINE}`，新增 `FAMINE_STAGE_TREASURES = {2: FAMINE_P2_TREASURES, 3: FAMINE_TREASURES}`。
   - 一阶无独立法宝层；二阶显示二阶短剑法宝层、三阶显示三法宝层，均以 `show_behind_parent = true` 垫在身体层下方（经脚本实核，二阶与三阶「身体层盖在法宝层上」与定稿合成图集均 0 像素差异）。
   - 阶段切换时在 `XTianqiHorsemenArt.update_sprite` 同一帧内原子替换身体层贴图、`sp.look`、当前帧 `region_rect` 及对应阶段法宝层，保留当前 `motion`/`_frame`/`_tick`，并在 `XBattlerSprite._show_frame` 末尾调用 `XTianqiHorsemenArt.sync_frame` 保证物理帧切格即时对齐法宝层，不闪、不错帧。
   - `XBossHpBar` 与 `XOTBBar.Icon` 通过 `XTianqiHorsemenArt.face_key` 监听阶段图集变化，做题家 1→2→3 阶切换时顶上首领血条头像与行动条头像同步换头。
   - **35 层影子与开场生存战显示规则**：照现有 `XTianqiHorsemen._check_phase` 与 `sync_fight` 规则（`mode != "body"` 时无突破阶段、`phase` 恒为 1），35 层影子与开场生存战固定按 **一阶**（`Tianqi_Horsemen_Famine_p1`，无法宝层）显示；36 层本体战（含证道）随资历 0～4 一阶、5～9 二阶、≥10 三阶自动切换。

3. **混子三小弟接入与招式动作对照表**：
   - 已核对 `modes/xiyou/tianqi_data/horsemen.json` 的 `knights.plague.minions` 与定稿三套图集，三者名称、代号、外观、招式完全对应，未改名或改招式。
   - `XTianqiHorsemen._minion_rec` 调用 `XTianqiHorsemenArt.dress_minion`，不加 `<Hide HP Gauge>` 以保留小弟脚下血条；`appearances.json` 登记三张图均带 `"nativePixels": true`，按原图 1:1 像素显示（不走 `add_factor` 放大，比骑士矮）。

   | 代号 | `horsemen.json` 名称 | 成品图集（1152×768，128×128/格） | 可见高（待机） | 招式键／招式名 | 配对 18 动作 |
   | --- | --- | --- | ---: | --- | --- |
   | A | 混子小弟A·板砖 | `Tianqi_Horsemen_Plague_Brick.png` | 88 px | `minion_brick`／拍板砖 | S07 `swing`（冲步抡砖） |
   | B | 混子小弟B·喷嚏 | `Tianqi_Horsemen_Plague_Sneeze.png` | 72 px | `minion_sneeze`／打喷嚏 | S10 `spell`（仰头憋气喷雾） |
   | C | 混子小弟C·喇叭 | `Tianqi_Horsemen_Plague_Horn.png` | 96 px | `minion_cheer`／起哄 | S09 `skill`（抬喇叭向前喊） |

   - 小弟受击走 S04 `damage`（不再闪白）、濒死走 S14 `dying`、倒地走 S17 `dead` 停末帧；新增 `XBattlerSprite.appear()` 对 `hold_dead` 敌人重混复活时立刻切回 `walk` 待机，避免重混淡入时仍躺地。

4. **名牌、血条、状态图标、脚下影子、点选范围实测重调**：
   - 骑士本体沿用 `NAMEPLATE_DROP = 34.0`（勇者终末变大照 T997 同步放大让位）；混子三小弟新增 `MINION_NAMEPLATE_DROP = 23.0` 与紧凑小血条顶 `MINION_HP_TOP = 30.0`，让名牌落在脚底之下（不压鞋）、血条紧贴名牌下方（总占 32 px）。
   - 实机 1280×720 量测（瘟疫满员与瘟疫开盾＋三小弟全挂中毒状态图标）：
     - A·板砖 `home=(142,335)`：身框 `y=248..335`，名牌 `335..359`，血条 `360..368`，距 B 头顶 `399` 净空 31 px；影子 `rx=27, ry=7`。
     - B·喷嚏 `home=(142,470)`：身框 `y=399..470`，名牌 `470..494`，血条 `495..503`，不压 C 喇叭最顶 `503`；状态图标右缘 `246` 距混子左缘 `254` 净空 8 px；影子 `rx=25, ry=6`。
     - C·喇叭 `home=(142,600)`：身框 `y=503..600`，名牌 `600..624`，血条 `625..633`，距左下角行动条小圆顶 `641` 净空 8 px；影子 `rx=42, ry=10`。
     - 瘟疫满员／开盾带状态均 **0 互盖**（`over=[]`），四骑士与三小弟全部点选全中自己（`click_ok=true`），倒地时地面影子随 S17 末帧自动拉宽（小弟下限调至站 22／倒 34）。

5. **实机影像与待机肉眼复核（树外，不入公开仓）**：
   - 全部存放在树外 `/Users/kyo/orca/workspaces/t999_交接/`（共 27 张 PNG＋9 段游戏真实速度 `10 fps = 100ms/格` 4 帧 `[0,1,2,1]` 循环 GIF）：
     - 四位骑士满员 1280×720 与 20:9（2400×1080）各 4 张，另附瘟疫开盾带状态图标 1 张；
     - 做题家一、二、三阶 1280×720 各 1 张；
     - 混子三小弟待机、出招、受击、濒死、倒地各 1 张（3×5 = 15 张）；
     - 四位骑士（含做题家一、二、三阶）加三个小弟真实速度待机循环动图 9 段。
   - 全部实机图已逐张肉眼检查，9 套成品图待机 S00 经十段全身联动检查（8 套 10/10，喇叭 9～10/10），确认整个身体都在呼吸律动、脚底钉稳、未发现画面问题。

6. **返修 1：做题家背后短剑避让小怪 B、并主线 `6f9d4ba9b` 与重拍干净图／动图**：
   - **坐标微调（`modes/xiyou/tianqi_data/horsemen.json` `layout.famine.adds`）**：做题家 `[232, 450]` 与小怪 A `[344, 426]` 不动；小怪 B 由 `[134, 335]` 竖直上移至 `[134, 266]`（x 不变，仅上移 69 px），小怪 C 由 `[134, 575]` 对称微调下移至 `[134, 585]`（x 不变，仅下移 10 px；身体顶 502 离做题家名牌底 485 留 17 px，血条底 605 离左下角行动条占区顶 616 留 11 px）。B 身体顶 183 离左上角规则条留 43 px，名牌左缘 63 不出屏，状态图标与做题家身体最小距 14 px。
   - **全 18 动作 × 3 帧法宝层 vs 三只小怪（身体实像素／名牌／血条／状态图标）量测**：
     - 对 B（`[134, 266]`）：二阶全 18 动作最小间隙 `body ≥ 45 / plate ≥ 44 / hp ≥ 25 / icon ≥ 35 px`（待机短剑距名牌 51 px、距血条 32 px）；三阶全 18 动作最小间隙 `body ≥ 28 / plate ≥ 27 / hp ≥ 7 / icon ≥ 29 px`（最极限为 S10 `spell` 题海战术飞剑上扬，仍留 7 px ≥ 6 px；待机短剑距名牌 51 px、距血条 32 px）。
     - 对 C（`[134, 585]`）：二阶、三阶全 18 动作与身体／名牌／血条／状态图标均 0 碰撞。
     - 对固定不动的 A（`[344, 426]`）：二阶、三阶待机 S00 `walk` 均 0 碰撞；非待机时因 A 固定在右侧，右侧法宝前端短暂穿过 A 左缘：二阶 S06 `thrust`（A 身 9 px）、S17 `dead`（倒地时骑士阵亡小怪同步退场）；三阶 S06 `thrust`（A 身 62 px、A 名牌 127 px）、S10 `spell`（A 身 105 px、A 名牌 71 px）、S07 `swing`（A 身 38 px）、S04 `damage`（A 身 6 px）、S09 `skill` 百亿剑雨大招（A 身 1 px）、及 S03/S05/S08/S14/S15/S16/S17 非常规或倒地帧。
   - **T997 布局专项更新**：`tests/xiyou_t997_horsemen_layout.gd` 新增 `_famine_treasure_clear` 校验 B/C 新坐标、B 在屏内、二阶与三阶左侧法宝全常规动作距 B 身体／名牌／血条／状态图标 ≥ 6 px（74/74 全过）。
   - **重拍干净实机图与动图（`/Users/kyo/orca/workspaces/t999_交接/`）**：用静默战斗场景重拍无伤害数字、无消散特效的 1280×720 与 20:9 做题家一／二／三阶待机图（`05_做题家_一阶_1280x720.png`、`06_做题家_二阶_1280x720.png`、`07_做题家_三阶_1280x720.png`、`06_做题家_二阶_20x9.png`、`07_做题家_三阶_20x9.png`，另附 `06b_做题家_三阶带状态图标_1280x720.png`），并重录干净的一／二／三阶真实速度待机循环动图 3 段。
   - **并主线 `6f9d4ba9b`**：`git merge 6f9d4ba9b` 零冲突自动合入（自动合并 `battle_logic.gd`、`天启篇数据校验.py`、`发行空壳特例.json`，无手工冲突）。

## 变更记录草稿

## 2026-12-30 【小A·未经审查】T999 四骑士新待机、做题家一二阶与混子三小弟像素图集接入（dev.待定）

- 依据 D441～D444、D543、D550、D557，重导勇者、莉co、做题家三阶、混子 18 动作新图（待机与接缝修订版），新增做题家一阶身体层、二阶身体层＋二阶短剑法宝层及混子三小弟（板砖／喷嚏／喇叭，128×128 格）共 11 张像素图集至 `content/tianqi/horsemen/`；导出脚本内置 RGBA 逐像素校验 11/11 一致。
- 做题家 36 层本体／证道按 1→2→3 阶同帧原子切换身体层与对应法宝层（一阶无、二阶短剑、三阶三法宝），物理帧换格同步不闪不错帧，顶上 Boss 血条与行动条头像同步换头；35 层影子与开场生存战照现有规则固定按一阶显示。
- 混子三小弟替掉占位壳，按原图 1:1 像素显示，招式对应板砖→`swing`、喷嚏→`spell`、喇叭→`skill`，受击 `damage`、倒地停末帧、重混复活恢复 `walk`；重调小弟名牌、紧凑血条与自适应地面影子，瘟疫满员与开盾挂状态均零互盖、点选全中。
- 更新专项 `xiyou_tianqi_horsemen_art`（163/163，含同种子开关对比四线战斗结果一致）与 `content/tianqi/horsemen/README.md`；发行空壳与 `content/tianqi/*` DENY 排除校验通过，西游档零改动。
- 玩家可见：启封四骑士战换上新版呼吸待机图集，做题家随阶段切换一／二／三阶外观与法宝，混子三个小弟换上各自专属像素小人与动作。

## 交接板

- 下一步：无
- 用户试玩说明：启封 36 层四骑士战里，四位骑士待机更自然，做题家一／二／三阶各自独立换装并显示对应法宝，混子身后的板砖、喷嚏、喇叭三个小弟换成专属像素动作
- 需要用户决定：无

## 进度账

- 无

## 可优化（流程／工具／效率）

- 已做：`03_再刷重制_Godot/03_转换工具/天启四骑士美术导出.py` 内置 RGBA 解码逐像素比对，重导时自动校验产物与定稿逐像素一致（回退：去掉 `decode_rgba` 校验两行即可）。

## 动了的共用函数和开关

计数命令：`git grep -nE '[^[:alnum:]_]函数名[[:space:]]*\(' -- '*.gd' | grep -v 'func 函数名('`。

| 函数／开关 | 调用方 N 处 | 逐处结论 |
| --- | --- | --- |
| `XBattlerSprite.body_center_x` | 8 处（精灵 3、场景 2、骑士美术 1、测试 2） | 放宽至 `is_animated_battler`，混子三小弟共用真实身体中心；其余敌人与西游档恒返 `0.0`，行为不变 |
| `XBattlerSprite._show_frame` | 4 处（精灵 4） | 末尾对 `XEnemy` 调 `XTianqiHorsemenArt.sync_frame(self)`；仅做题家可见法宝层同步矩形，其余敌人速返、发行空壳为空操作 |
| `XBattlerSprite.appear` | 4 处（场景 1、测试 3） | 仅当 `sv && look.hold_dead && motion == "dead"` 时重置为 `"walk"`，解决混子小弟倒地重混复活仍躺地；普通敌人 `hold_dead == false`，无影响 |
| `XBattleScene._paint_enemy` | 2 处（场景 1、测试 1） | 仅当 `XTianqiHorsemenArt.minion_hp_top(e) >= 0.0`（混子三小弟）时用紧凑血条顶 y；其余敌人与发行空壳恒返 `-1.0` 走原 `XSkinEnemyHp.bar_top` |
| `XBattleScene._perform_damage` | 3 处（场景 2、测试 1） | 放宽至 `is_animated_battler`，让混子三小弟受击播 `damage`；其余敌人与西游档照旧 `blink()` |
| `XBossHpBar.step`／`_build`／`_refresh_all`／`_refresh_identity` | `step` 312 处（同名含别类）、`_refresh_identity` 1 处、`_refresh_all` 2 处 | 新增 `_shown_art` 仅在 `XTianqiHorsemenArt.face_key(battler)` 变化时刷 `_face_tex`；西游档与发行空壳恒返 `""`（已登记 `发行空壳特例.json` 空值安全），绝不触发刷新 |
| `XOTBBar.Icon._init`／`_process` | OTB 内部建图标与逐帧刷新 | 抽出 `_refresh_face()`，混子三小弟头像启用 `head_rect` 裁头，做题家换阶同步刷头像；西游档 `face_key` 恒 `""`，零额外刷新 |
| `XTianqiHorsemenArt.nameplate_drop` | 4 处（场景 1、测试 3） | 骑士维持 `34.0 * layout_mul`，混子三小弟 `23.0 * layout_mul`，其余敌人与发行空壳恒返 `0.0` |
| `XTianqiHorsemenArt.action_motion` | 10 处（场景 2、序列 1、测试 7） | 放宽至 `is_animated_battler` 并补混子三小弟 3 招；其余敌人与关闭开关恒返 `""` |
| `XTianqiHorsemenArt.sync_fight`／`sync_enemy`／`update_sprite` | 4／2／16 处 | 支持做题家 1/2/3 阶身体与法宝层同帧原子切换、35 层影子与生存战锁一阶；其余线与西游档行为不变 |

## 验证

- 云端：没跑云端（留给合批；`选测.py main --list` 因新增 `content/tianqi/horsemen/*.png` 与动到 `battle_scene`/`battler_sprite` 判定为整轮，按公共规矩 v1.13 整套留给合批）。
- 本机单槽专项与直接相关（9 场全绿）：
  - `xiyou_tianqi_horsemen_art`：**163/163**（含 11 张新图尺寸、54 格切割、做题家 1/2/3 阶同帧切换与物理帧同步、35 层影子／生存战锁一阶、混子三小弟招式演出／受击／倒地／重混复活／1:1 布局／不互盖、四线同种子开关对比战斗结果一致、西游零改动）
  - `xiyou_t997_horsemen_layout`：**74/74**（返修 1 新增饥荒 B/C 坐标与二／三阶法宝距 B ≥ 6 px 断言，含同种子站位无关验证）
  - `xiyou_tianqi_horsemen`：**96/96**
  - `xiyou_tianqi_horsemen_battle`：**155/155**
  - `xiyou_tianqi_famine`：**96/96**（返修 1 并主线后补跑）
  - `xiyou_boss_hp_bar`：**146/146**
  - `xiyou_appearance`：**37/37**
  - `xiyou_battle_ui`：**182/182**
  - `xiyou_battle_layout`：**78/78**
  - `xiyou_determinism`：**372/372**
- 导出与静检：
  - `天启四骑士美术导出.py`：11/11 RGBA 逐像素核对一致，目录共 12 张 PNG。
  - `语法检查.py`：1811 个 `.gd`，0 个问题。
  - `天启篇数据校验.py`：全部通过（无 `参数.json` 对照跳过）。
  - `发行空壳.py check`：165 个脚本、1831 个函数全部通过。
  - 发行包与排除检查：`测试导出过滤.py` 通过、`测试发行空壳.py` 34/34 通过、`测试发行预设排除检查.py` 23/23 通过、`发行内容审计.denied` 12/12 命中 `content/tianqi/*` 不进西游包。
  - `工具回归.py`：提交前 28/29 通过（唯一未过为 `测试量数公共.py` 因未提交工作树指纹 ≠ HEAD），提交后重跑 `测试量数公共.py` 验证通过。

## 本分支提交

- 继承 T997 基线 `0f1101218`
- `de9efac50` T999 四骑士新待机、做题家一二阶与混子三小弟像素图集接入
- 合并主线 `6f9d4ba9b`（零冲突）
- （返修 1 提交见 git log）T999 返修 1：饥荒小怪 B/C 微调避让做题家短剑法宝、布局专项补断言与重拍干净图／动图
