# 交付：luiluu/t656

- 车道／工作者：小A（Neon＋high，职级 P8）· T656 芙空与咩咩子大招全屏演出接入（含 R1 代码返修＋R2 换入 T664 透明特效层）
- 状态：可合并
- 公共规矩 v1.8＋附则 A
- 基线：`main` `d6c05e129`（含 `github/main` `2a0a348e4`，dev.1004）

## 变更记录草稿

## 2026-12-02 【小A·T656·未经审查】天启篇接入芙空与咩咩子四个大招一次性全屏演出（封面停拍＋T664 4段手绘特效，含 R1／R2 返修）（dev.待定）

- 玩家可见：天启篇中芙空（奥义·赤红彗星、奥义·彗星终焉）与咩咩子（破棘灭尽旋·天、破棘灭尽旋·极）施放四个大招时，将播放「全屏角色半身＋招式名封面停拍 → 回到战斗画面播放 4 段独立手绘透明特效」的一次性演出，封面不被角色压字、特效按实际敌方目标中心对齐、播完后干净退场恢复原战斗画面，不做常驻领域；原版西游存档零改动，大招数值系数与 MP 消耗未动。
- 依据 Kyo 12-01 定稿口径、私密仓素材定稿、cc Opus 核查 R1 意见（`协作交接/核查/核查_T656_cc.md`）与小o T664 透明特效定稿（私密仓提交 `a92ba8f9`、`e5c91d2e`）：
  - **可替换封面资源位（`03_再刷重制_Godot/01_Godot工程/content/tianqi/fukong_ult/`，1280×720 PNG）**：
    - `cover_red_comet.png`（奥义·赤红彗星 `11511`）：取私密仓 `T652_r5_奥义·赤红彗星_封面.png`（提交 `761012af`）。
    - `cover_comet_finale.png`（奥义·彗星终焉 `11523`）：取私密仓 `T652_r7_奥义·彗星终焉_封面.png`（提交 `253540e8`）。
    - `cover_ruiner_dive.png`（破棘灭尽旋·天 `11534`）：取私密仓 `T652_r7_破棘灭尽旋·天_封面.png`（提交 `253540e8`）。
    - `cover_king_dive.png`（破棘灭尽旋·极 `11543`）：取私密仓 `T652_r7_破棘灭尽旋·极_封面.png`（提交 `253540e8`）。
    - 后续换图只需直接替换对应文件名即可，代码零改动。
  - **R2 换入小o T664 四招 4 段独立透明手绘特效层（16 张紧裁有效区 RGBA PNG，总大小由约 18MB 降至约 4.8MB）**：
    - 全部替换为私密仓 `重制设定/美术定妆图/_候选/T664_特效透明层/` 16 张 `fx_*.png`（提交 `a92ba8f9`、`e5c91d2e`），彻底消除初版抠图残留、直角切边与旋风透洞。
    - 在 `XTianqiFukongUltFx.FX_RECTS` 中精确登记同目录 `placement_1280x720.csv` 的 16 个 1280×720 落位矩形，与 `resolve_anchors` 算出的实际目标偏移叠加（`rect.position + align_offset + anim_offset`，缩放锚点置于每张紧裁特效中心），适配任意敌群与单体站位。
    - 素材放于 `content/tianqi/fukong_ult/`（已在 `export_presets.cfg` 与 `发行内容审计.py` 的 `content/tianqi/*` 排除名单内，西游发行包零渗漏）。
  - **大招演出模块与战斗场景双层接入（含 R1 四项返修）**：
    - **R1 P2-1 双节点拆层**：`03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/tianqi_fukong_ult_fx.gd`（`XTianqiFukongUltFx`）将 `_cover` 与封面压暗 `_cover_dim` 拆成独立第二节点 `TianqiFukongUltCover`，在 `battle_scene.gd:_ready` 中挂在 `screen_fx` 之后、`record` 与 `ui` 之前；特效舞台 `_stage` 与战场压暗 `_dim` 保留原位（`dim` 之后、`field` 之前）。两个节点均纳入 `_cam_base` 随镜头震动，`stop()` 与 `_exit_tree()` 同步清理。封面显现期间以 `COVER_Z = 6` 覆盖角色／敌人／名牌／血条（绝不用 `visible = false` 藏 `field`），同时临时将 `ui`／`low_ui`／`record` 保持在 `COVER_UI_Z = 7`，封面结束进入特效段或 `stop()` 时立即还原原 `z_index`。
    - **R1 目标中心对齐**：`resolve_anchors(scene, l, hits)` 与 `start_for_scene(scene, l, hits)` 按技能 `scope` 与实际在场目标实时计算目标中心（单体跟指定目标中心、全体跟存活敌群中心，芙空起势段跟施法者），按相对样稿基准的平移量驱动紧裁特效精准落位对齐。
    - **R1 P3-1 变速统一**：`speed_scale()` 改用 `XSkin4A.battle_speed_mult()`，删除旧手写换算表与不符注释。
    - **R1 P3-3 测试隔离本机配置**：专项测试开局设置 `XConfig.path_override = "user://test_xiyou_tianqi_fukong_ult_fx_options.json"`，结束时清理并还原，不读写本机真实 `options.json`。
    - **按派单暂不动项**：P3-2（不看 `CombatSkillAnimation` 开关）与 P3-4（演出后原技能动画再播一遍）按派单暂保持原样，待 Kyo 实机看后再定。
    - 补登 `03_再刷重制_Godot/07_开发环境/选测对照.json` 的 `fukong_ult_art` 组（映射 `content/tianqi/fukong_ult/*` 到大招演出、芙空／咩咩子 K1～K3 及无量空处专项）。
- 实机交付截图（全部已入仓，1280×720，`--audio-driver Dummy` 实机战斗画布拍摄，R2 换入 T664 特效图后重拍，共 13 张，全部 MD5 唯一）：
  - 奥义·赤红彗星：`00_项目管理/归档/交付截图/luiluu_t656/01_red_comet_cover.png`、`00_项目管理/归档/交付截图/luiluu_t656/01_red_comet_fx.png`、`00_项目管理/归档/交付截图/luiluu_t656/01_red_comet_after.png`
  - 奥义·彗星终焉：`00_项目管理/归档/交付截图/luiluu_t656/02_comet_finale_cover.png`、`00_项目管理/归档/交付截图/luiluu_t656/02_comet_finale_fx.png`、`00_项目管理/归档/交付截图/luiluu_t656/02_comet_finale_after.png`
  - 破棘灭尽旋·天：`00_项目管理/归档/交付截图/luiluu_t656/03_ruiner_dive_cover.png`、`00_项目管理/归档/交付截图/luiluu_t656/03_ruiner_dive_fx.png`、`00_项目管理/归档/交付截图/luiluu_t656/03_ruiner_dive_after.png`
  - 破棘灭尽旋·极：`00_项目管理/归档/交付截图/luiluu_t656/04_king_dive_cover.png`、`00_项目管理/归档/交付截图/luiluu_t656/04_king_dive_fx.png`、`00_项目管理/归档/交付截图/luiluu_t656/04_king_dive_after.png`
  - 换敌群站位实拍证明（troop 4【守层者】里德单首领站位，T664 紧裁音爆核心随首领坐标平移居中对齐）：`00_项目管理/归档/交付截图/luiluu_t656/05_alt_formation_fx.png`
- 验证：
  - 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_fukong_ult_fx.tscn`（`--audio-driver Dummy`）：R2 本机无头 `69/69` 通过（含 16 张 T664 紧裁尺寸与 `FX_RECTS` 落位校验）；实机窗口带 13 张截图 `82/82` 通过。
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：99 个脚本，998 个函数都有（退出码 0）。
  - 云端选测：
    - R2 提交 `c9948f05eb`（`ci/luiluu/t656`，基准 `88c5532a76`，含 `fukong_ult_art` 全部 5 场景及事件对照）：9/9 场景、1 片全部通过，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46829014302 。
    - R1 提交 `1c9690fb29`（`ci/luiluu/t656`，基准 `3a0cdd8a13`）：181/181 场景、6 片全部通过，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46825343935 。
    - 初版提交 `43a968c08a`（`ci/luiluu/t656`，基准 `2a0a348e43`）：196/196 场景、7 片全部通过，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46821161645 。
- 提交：`a281a223a`、`43a968c08`、`3a0cdd8a1`、`1c9690fb2`、`88c5532a7`、`c9948f05e`

## 交接板

- 下一步：可安排最终复核并由总装合并 `luiluu/t656`。
- 用户试玩说明：天启篇中芙空与咩咩子的四个大招（奥义·赤红彗星、奥义·彗星终焉、破棘灭尽旋·天、破棘灭尽旋·极）施放时播放全屏封面切入与小o 重绘的 4 段干净透明手绘特效演出（封面不被角色压字、特效随敌方站位对齐），一次性播完后恢复原战斗画面；西游档无变化。
- 需要用户决定：无（P3-2 不看技能动画开关、P3-4 演出后原技能动画再播一遍，待 Kyo 实机体验后决定）。

## 进度账

- T656 芙空与咩咩子大招全屏演出接入（含 R1 返修＋R2 换入 T664 透明特效层）：0% → 100%，双节点封面拆层、T664 16 张紧裁透明特效按 `placement_1280x720.csv` 落位与目标中心对齐、变速复用 `XSkin4A.battle_speed_mult()`、测试配置隔离、13 张重拍实机截图及三轮云端选测（196/196 + 181/181 + 9/9）全部通过。

## 可优化（流程／工具／效率）

- 已做：在 `03_再刷重制_Godot/07_开发环境/选测对照.json` 补登 `fukong_ult_art` 组（映射 `content/tianqi/fukong_ult/*`），将云端选测由整轮 880 场景收窄至精准选测（R2 仅跑 9 场景 1 片、7.7 分钟）；回退只需删除该规则与分组两行。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleScene._ready` | 65 处战斗相关（`git grep -nE '[^[:alnum:]_]_ready[[:space:]]*\(' -- '*.gd'` 全仓 950 处，仅 `XBattleScene` 节点入树回调受影响） | 仅在 `dim` 与 `field` 之间挂 `_build_fukong_ult()`、在 `screen_fx` 与 `record`/`ui` 之间挂 `_build_fukong_ult_cover()`；西游档 `XTianqi.active` 为假直接返回 `null` 不建节点，天启篇仅挂载隐藏且 `MOUSE_FILTER_IGNORE` 的两个节点并纳入 `_cam_base`，不影响原有布局与输入 |
| `XBattleScene._play` | 60 处（`git grep -nE '[^[:alnum:]_]_play[[:space:]]*\(' -- '*.gd'` 全仓 69 处，含 `battle_scene.gd` 7 处及战斗测试调用） | 仅在 `XTianqiFukongUltFx.ult_action(logic, l)` 为真时（天启篇且芙空／咩咩子施放 4 个指定大招、非 `fast_fighting`、非默认 `force_auto`）播放一次性演出并在末尾 `_stop_fukong_ult()`；其余所有角色、技能、西游档与自动批测调用均直接跳过，原有流程与帧序零变化 |
| `XBattleScene._exit_tree` | 1 处（`git grep -nE '[^[:alnum:]_]_exit_tree[[:space:]]*\(' -- '*.gd'` 全仓 13 处，仅 `battle_scene.gd` 1 处） | 仅调 `_stop_fukong_ult()` 同步清理特效与封面两节点并还原临时 `z_index`，防止战斗中途退场残留，不影响 `_stream.finish()` 原收尾逻辑 |
| `XBattleScene._sukuna_fx` | 6 处（`git grep -nE '[^[:alnum:]_]_sukuna_fx[[:space:]]*\(' -- '*.gd'`） | 未修改 `_sukuna_fx` 函数体本身，仅在其定义后紧邻新增 `_fukong_ult` 相关成员与方法（diff 上下文相邻），宿傩伏魔御厨子与神灶：开行为零变化 |

## 本分支提交

- `a281a223a` T656：接入天启篇芙空与咩咩子四个大招全屏一次性演出（封面停拍＋4段手绘特效）
- `43a968c08` T656：选测对照补登 content/tianqi/fukong_ult/* 归入 fukong_ult_art 组，避免新增大招素材落整轮
- `3a0cdd8a1` T656：新增交付单 luiluu_t656.md（含 12 张实机截图与云端选测 run 46821161645）
- `1c9690fb2` T656 返修 R1：封面拆层至 screen_fx 后且不藏 field、特效按目标对齐、复用 battle_speed_mult、测试隔离 options.json 并重拍 13 张实机截图
- `88c5532a7` T656 返修 R1：更新交付单 luiluu_t656.md（补齐 R1 返修、13 张截图与云端选测 run 46825343935）
- `c9948f05e` T656 R2：换入小o T664 16张紧裁透明特效层、按 placement_1280x720.csv 接入目标对齐并重拍 13 张实机截图
