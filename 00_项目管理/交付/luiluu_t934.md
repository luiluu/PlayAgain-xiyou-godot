# 交付：luiluu/t934

- 车道／工作者：T934 芙空、咩咩子专属头像接入（小A，gemini-4-neon-high）
- 状态：可合并

## 变更记录草稿

## 2026-12-25 【小A·T934·未经审查】芙空、咩咩子接入定稿专属头像与 battlerName 新战斗图（dev.待定）

- 玩家可见：无（芙空、咩咩子未开放，西游档零变化）
- 接图与导入：按 Kyo 12-25 定稿（D531）将原图 `芙空_A.png`、`咩咩子_B.png`（144×144 单格 RGBA PNG，像素级原样拷贝、SHA-256 一致）接入 `03_再刷重制_Godot/01_Godot工程/content/tianqi/fukong_miemiezi_face/`（`TianqiFukong_Face.png`、`TianqiMiemiezi_Face.png`），同步生成无损 `.png.import` 与目录 `README.md`，并在 `03_再刷重制_Godot/07_开发环境/选测对照.json` 登记素材目录与新专项场景。当前西游发行包照旧由 `发行内容审计.py` 排除 `content/tianqi/*`，验收包与后续启封发行包凭 `.png.import` 可直接读取。
- 头像与战斗图全页接入：`modes/xiyou/core/tianqi_fukong.gd` 新增可回退开关 `FACE_ART`、`BATTLER_ART` 及 `face_path()`、`battler_path()`、`actor_rec_for(id, is_tianqi, base)`，在 `_build_actor_rec` 覆写 `faceName`（`TianqiFukong_Face`／`TianqiMiemiezi_Face`）、`faceIndex = 0`、`battlerName`（`TianqiFukong_SV`／`TianqiMiemiezi_SV`）；`modes/xiyou/core/xdb.gd` 的 `img_path()` 增加 `faces` 与 `sv_actors` 对应分支。缺图或关闭开关时返回空路径兜底，不退回里德的脸或旧战斗图。
- 跨档／冷启动与进阶页修复：修复 T920 奉神老妪「进阶」页（`actor_advanced.gd` -> `XSkinRosterPage.draw_battler`）、修炼场（`training_scene.gd`）、开局页（`tianqi_start_page.gd`）、大厅入场过场（`tianqi_hall_intro.gd`）此前按 `battlerName` 落回里德 `Actor11_1` 的问题；为无激活存档或跨档读天启存档的入口（`tianqi_start_page.gd`、`entry.gd`、`skin_save_page.gd`、`save_scene.gd`、`tianqi_hall_intro.gd`，以及经 `XTianqiStartPage._face` 取图的 `tianqi_free_pick.gd`）接入 `XTianqiFukong.actor_rec_for`，确保冷启动开局、存档页与自选页均取到两人专属头像与战斗图。
- 边界保持与专项核对：里德（11）与轮回者·里德（183）未动；西游档路径与结果零变化；启封未解锁态图鉴仍为剪影遮蔽。新增专项 `tests/xiyou_tianqi_fukong_face.tscn/.gd`，并通过反向验证（3/3）及电脑 1280×720、手机 2340×1080 双端共 28 张实机截图放大核对。

## 交接板

- 下一步：cc 核查 T934（`luiluu/t934`）
- 用户试玩说明：无（芙空、咩咩子未开放）
- 需要用户决定：无

## 进度账

- 无变化（启封角色美术与界面接入，未改动主表进度）

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDB.img_path` | 152 处（`git grep -nE '[^[:alnum:]_]img_path[[:space:]]*\(' -- '*.gd'`） | 调用方 152 处逐处结论：改动仅在 `folder == "faces"` 对 `TianqiFukong_Face`／`TianqiMiemiezi_Face` 走 `XTianqiFukong.face_path`、在 `folder == "sv_actors"` 对 `TianqiFukong_SV`／`TianqiMiemiezi_SV` 走 `XTianqiFukong.battler_path`。其余 150 处传其它目录或其它文件名的调用全部落回原逻辑，西游档及里德 `ld`／`Actor11_1` 路径和结果完全不变；命中这两个专属名字时受影响，直接解析到专属头像与 T914 新战斗图，图缺失或关开关时返回 `""` 不退回里德。 |
| `XTianqiFukong.actor_rec` | 2 处（`git grep -nE '[^[:alnum:]_]actor_rec[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处（定义 1 处 + `modes/xiyou/core/xdb.gd:232` 调用 1 处）逐处结论：仅天启档激活且 `id` 为 181／182 时在原有覆写基础上补充 `faceName`、`faceIndex = 0`、`battlerName`；非天启档或其他角色 ID（含 11 里德、183 轮回者·里德）直接原样返回 `base`，不会被改坏。 |
| `XTianqiFukong.actor_rec_for` | 7 处（`git grep -nE '[^[:alnum:]_]actor_rec_for[[:space:]]*\(' -- '*.gd'`） | 新增函数，共 7 处（定义 1 处 + 6 处调用：`entry.gd:771`、`save_scene.gd:240`、`skin_save_page.gd:209`、`tianqi_hall_intro.gd:192`、`tianqi_start_page.gd:195,862`）。仅当 `is_tianqi == true` 且 `id` 为 181／182 时返回覆写后记录，西游存档（`is_tianqi == false`）和其他角色 ID 全部原样返回 `base`。 |
| `XSkinSavePage.card_info` | 11 处（`git grep -nE '[^[:alnum:]_]card_info[[:space:]]*\(' -- '*.gd'`，含同名 `XSkinPartyPage.card_info` 2 处） | 调用方 11 处逐处结论：其中 `XSkinSavePage.card_info` 定义 1 处 + `skin_save_page.gd:452` 渲染 1 处 + `tests/xiyou_tianqi_titles.gd` 2 处 + `tests/xiyou_ui_skin_card_j.gd` 5 处。仅将队伍头像记录来源由直读 `XDB.rec("Actors", id)` 改为 `XTianqiFukong.actor_rec_for(id, XSave._is_tianqi_data(d), XDB.rec("Actors", id))`；西游存档 `XSave._is_tianqi_data(d)` 为假，返回值与改动前完全一致，天启存档在冷启动或西游档打开读档页时也能正确读出两人头像。 |
| `XTianqiFukong.FACE_ART`／`BATTLER_ART` | 开关（`modes/xiyou/core/tianqi_fukong.gd` 新增，经 `face_path` 2 处、`battler_path` 在 `tianqi_fukong.gd` 与 `xdb.gd:396` 2 处使用） | 默认 `true`；设为 `false` 时 `face_path`/`battler_path` 返回 `""`、`_build_actor_rec` 置空对应字段，提供可回退兜底且不退回里德素材；发行空壳自动对 `face_path`/`battler_path`/`actor_rec_for` 走规则 2。 |

## 全仓借里德图（181／182）扫描清单与结论

按验收第 3 条及协调补充核查要求（T920 奉神老妪进阶页样图 `1280_advance_guide.jpg`），全仓检索 `181`、`182`、`ld`、`Actor11_1`、`faceName`、`battlerName`、`XDB.rec("Actors"` 后结论如下：

| 页面／模块 | 原取图路径与借用里德原因 | 本次处理与现况 |
| --- | --- | --- |
| 奉神老妪「进阶」页（`actor_advanced.gd:134,888`、`skin_roster_page.gd:310`） | 读 `actor.data().battlerName`，原未覆写而沿用 11 号里德占位模板 `Actor11_1`，导致正中法阵显示里德旧小人（即 T920 样图问题） | `_build_actor_rec` 覆写 `battlerName` 为 `TianqiFukong_SV`/`TianqiMiemiezi_SV`，`XDB.img_path("sv_actors", ...)` 解析到 T914 新战斗图；进阶页正中、名单头像均已为两人专属图 |
| 修炼场（`training_scene.gd:230`、新皮 `skin_training_page.gd`） | 旧版按 `battlerName` 读 `Actor11_1`；新皮左侧名单与右卡按 `faceName` 读 `ld` | 新旧修炼场均已切换为两人专属新头像与 T914 战斗图 |
| 开局页／阵容预览（`tianqi_start_page.gd:195,862,905`） | 冷启动无 `XState.current`，直读 `XDB.rec("Actors", id)` 绕过 `actor_rec`，且 `_sv_frames` 按 `battlerName` 读 `Actor11_1` | 改为 `XTianqiFukong.actor_rec_for(id, true, ...)` + `sv_actors` 分支，头牌头像与下方站立战斗图均已换为己图 |
| 招募／自选弹窗（`tianqi_free_pick.gd`、`entry.gd:771`） | `tianqi_free_pick.gd` 经 `XTianqiStartPage._face` 取图；`entry.gd` `_tq_actor_row` 冷启动直读 `XDB.rec("Actors", id)` | 均改经 `actor_rec_for(id, true, ...)` 取到两人新头像（招募/自选界面实机截屏验证通过） |
| 存档页新旧两版（`skin_save_page.gd:209`、`save_scene.gd:240`） | 标题页冷启动或西游档打开读档页时 `XTianqi.active` 为假，直读 `XDB.rec("Actors", id)` 拿到里德脸 `ld` | 按 `XSave._is_tianqi_data(d)` 走 `actor_rec_for`；天启档显示新头像，西游档保持零变化 |
| 大厅入场过场（`tianqi_hall_intro.gd:192`） | 直读 `XDB.rec("Actors", lid)` 经 `_sv_frames` 读 `Actor11_1` | 改为 `actor_rec_for(lid, true, ...)`，显示 T914 新战斗图 |
| 主菜单队伍栏／环心／整队名单／右牌／状态页／人物图鉴／战斗队伍框／装备／技能／物品／换装／对话框／七印头像框 | 全部通过 `XActor.data()` -> `XDB.rec("Actors", id)` 读 `faceName`/`faceIndex`（原沿用里德 `ld`） | 经 `XTianqiFukong.actor_rec` 覆写 `faceName`/`faceIndex=0` + `XDB.img_path("faces", ...)` 统一换为两人新头像；启封未解锁态图鉴仍由 `XTianqiPlaceholders.book_silhouette` 遮蔽，西游档不列且零变化 |
| 行动顺序条（`otb_bar.gd`、`skin_otb_bar.gd`） | 走 `XAppearance.for_actor` 裁战斗侧视图首格头部 | 按协调确认口径 A 与全员一致，继续使用 T914 新战斗图首格裁头（不落里德，已入专项与实机截图核对） |
| 里德（11）与轮回者·里德（183） | 均不在 `XTianqiFukong.ACTORS` 内 | 保持不动，专项核对 11 仍用 `ld`/`Actor11_1`、183 仍走原占位逻辑 |

## 验证

- **没跑云端选测**：改了共用文件 `modes/xiyou/core/xdb.gd`，自动选测会触发整轮回归；派单要求本机单进程跑专项、不跑整套。
- **静态与发行工具检查**：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1667 个 `.gd`，0 问题（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：144 个脚本、1557 个函数全部对齐（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/测试导出过滤.py`：通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行预设排除检查.py`：583 个脚本/场景 × 3 发行预设，通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：26/26 项全部通过（退出码 0）
- **本机单进程（`CHECK_JOBS=1`）专项测试**（8 个场景全部 0 失败、0 SCRIPT ERROR）：
  - `tests/xiyou_tianqi_fukong_face.tscn`：83/83（无头模式）；111/111（实机截图模式，含 28 张渲染断言）
  - `tests/xiyou_tianqi_placeholder_battle_art.tscn`：67/67
  - `tests/xiyou_tianqi_placeholders.tscn`：55/55
  - `tests/xiyou_book_placeholder_t706.tscn`：76/76
  - `tests/xiyou_tianqi_fukong_k1.tscn`：63/63
  - `tests/xiyou_actor_advanced.tscn`：35/35
  - `tests/xiyou_training.tscn`：188/188
  - `tests/xiyou_save_page.tscn`：42/42
- **反向验证（`反向验证.py`，3/3 全部咬住，退出码 0）**：
  1. 撤掉 `modes/xiyou/core/xdb.gd` 中 `XTianqiFukong.face_path` 分支 -> `xiyou_tianqi_fukong_face` 报红
  2. 撤掉 `modes/xiyou/core/xdb.gd` 中 `XTianqiFukong.battler_path` 分支 -> `xiyou_tianqi_fukong_face` 报红
  3. 撤掉 `modes/xiyou/ui/skin/skin_save_page.gd` 中 `XTianqiFukong.actor_rec_for` -> `xiyou_tianqi_fukong_face` 报红
- **实机双端截图与逐张放大核对**（`00_项目管理/交付截图/luiluu_t934/`，共 28 张：电脑 1280×720 与手机 2340×1080 各 14 张）：
  - `1280_01_menu.jpg` / `phone_01_menu.jpg`（主菜单队伍栏与环心）
  - `1280_02_party_fk.jpg` / `phone_02_party_fk.jpg`（整队名单与右侧大牌：芙空）
  - `1280_02_party_mm.jpg` / `phone_02_party_mm.jpg`（整队名单与右侧大牌：咩咩子）
  - `1280_03_battle.jpg` / `phone_03_battle.jpg`（战斗右上队伍框、行动顺序条、站位战斗图）
  - `1280_04_book_fk.jpg` / `phone_04_book_fk.jpg`（人物图鉴：芙空）
  - `1280_04_book_mm.jpg` / `phone_04_book_mm.jpg`（人物图鉴：咩咩子）
  - `1280_05_status_fk.jpg` / `phone_05_status_fk.jpg`（状态页：芙空）
  - `1280_05_status_mm.jpg` / `phone_05_status_mm.jpg`（状态页：咩咩子）
  - `1280_06_save.jpg` / `phone_06_save.jpg`（冷启动存档页：天启档两人新头像 + 里德原头像）
  - `1280_07_start.jpg` / `phone_07_start.jpg`（开局阵容页：两人新头像 + T914 战斗图）
  - `1280_08_freepick.jpg` / `phone_08_freepick.jpg`（自选/招募弹窗：两人新头像）
  - `1280_09_advance_fk.jpg` / `phone_09_advance_fk.jpg`（进阶页：芙空名单新头像 + 法阵正中 T914 战斗图）
  - `1280_09_advance_mm.jpg` / `phone_09_advance_mm.jpg`（进阶页：咩咩子名单新头像 + 法阵正中 T914 战斗图）
  - `1280_10_training.jpg` / `phone_10_training.jpg`（修炼场：两人新头像）
  - 目视放大核对结论：全部 28 张截图均已高分辨率逐张查看，两人头像在所有方框与圆框（主菜单环心、图鉴圆框、状态页头像、队伍栏、存档格、开局卡、自选卡、进阶与修炼名单）内均清晰不糊、比例正常不变形、未切到头顶发饰与羊角、人脸居中；进阶页法阵正中与开局页下方均已由里德旧小人替换为 T914 新战斗图；战斗行动顺序条按口径 A 使用 T914 新战斗图裁头，未落里德；里德 11 全程保留原头像与原战斗图。

## 本分支提交

- 见 `git log bf2811029..luiluu/t934`（单一提交交付全部素材、接线、专项测试、截图与本交付单）
