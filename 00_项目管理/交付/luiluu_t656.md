# 交付：luiluu/t656

- 车道／工作者：小A（Neon＋high，职级 P8）· T656 芙空与咩咩子大招全屏演出接入
- 状态：可合并
- 公共规矩 v1.8＋附则 A
- 基线：`main` `d6c05e129`（含 `github/main` `2a0a348e4`，dev.1004）

## 变更记录草稿

## 2026-12-02 【小A·T656·未经审查】天启篇接入芙空与咩咩子四个大招一次性全屏演出（封面停拍＋4段手绘特效）（dev.待定）

- 玩家可见：天启篇中芙空（奥义·赤红彗星、奥义·彗星终焉）与咩咩子（破棘灭尽旋·天、破棘灭尽旋·极）施放四个大招时，将播放「全屏角色半身＋招式名封面停拍 → 回到战斗画面播放 4 段手绘战斗特效」的一次性演出，播完后干净退场恢复原战斗画面，不做常驻领域；原版西游存档零改动，大招数值系数与 MP 消耗未动。
- 依据 Kyo 12-01 定稿口径（只留封面停拍＋4 段战斗特效，不做常驻领域，层级照五条悟无量空处：战斗背景之上、角色和界面之下）与私密仓素材定稿：
  - **可替换封面资源位（`03_再刷重制_Godot/01_Godot工程/content/tianqi/fukong_ult/`，1280×720 PNG）**：
    - `cover_red_comet.png`（奥义·赤红彗星 `11511`）：取私密仓 `T652_r5_奥义·赤红彗星_封面.png`（提交 `761012af`）。
    - `cover_comet_finale.png`（奥义·彗星终焉 `11523`）：取私密仓 `T652_r7_奥义·彗星终焉_封面.png`（提交 `253540e8`）。
    - `cover_ruiner_dive.png`（破棘灭尽旋·天 `11534`）：取私密仓 `T652_r7_破棘灭尽旋·天_封面.png`（提交 `253540e8`）。
    - `cover_king_dive.png`（破棘灭尽旋·极 `11543`）：取私密仓 `T652_r7_破棘灭尽旋·极_封面.png`（提交 `253540e8`）。
    - 后续换图只需直接替换对应文件名即可，代码零改动。
  - **四招 4 段独立透明手绘战斗特效（16 张 1280×720 RGBA PNG）**：
    - 从私密仓 T652 r5（提交 `761012af`）与 r6（提交 `0f1901af`）定稿战斗内特效关键帧剥离 `DemonCastle1` 线性底图、样稿招式条／状态卡与样例精灵，还原四招各 4 段手绘 2D 动漫特效层（`fx_red_comet_01..04.png`、`fx_comet_finale_01..04.png`、`fx_ruiner_dive_01..04.png`、`fx_king_dive_01..04.png`），适配任意战斗背景。
    - 素材放在 `content/tianqi/fukong_ult/`（已在 `export_presets.cfg` 与 `发行内容审计.py` 的 `content/tianqi/*` 排除名单内，西游发行包零渗漏）。
  - **大招演出模块与战斗场景接入**：
    - 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/tianqi_fukong_ult_fx.gd`（`XTianqiFukongUltFx`）：仅在天启篇存档（`XTianqi.active`）挂载并触发；按 `battleAniSpeed` 自适应播放速度；依次演完「封面淡入→停拍→淡出」与「战斗画面 4 段特效（含各段定稿压暗氛围调色膜、段间交叉淡化与微动效）→ 第 4 段收尾淡出」，结束后调用 `stop()` 清空纹理与状态、恢复原战斗画面，绝无残留。回退开关 `XTianqiFukongUltFx.ENABLED = false`。
    - 接入 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_scene.gd`：在背景／领域／压暗层之后、`field`（角色与血条）与 `ui` 之前挂载 `_fukong_ult`（严格对齐无量空处层级）；在 `_play()` 行动触发处播完一次性演出；在 `_play()` 尾部与 `_exit_tree()` 兜底调用 `stop()`。
    - 顺手补登 `03_再刷重制_Godot/07_开发环境/选测对照.json` 的 `fukong_ult_art` 组（映射 `content/tianqi/fukong_ult/*` 到大招演出与芙空／咩咩子／无量空处专项），避免新增天启篇大招素材触发 880 场景整轮。
- 实机交付截图（全部已入仓，1280×720，`--audio-driver Dummy` 实机战斗画布拍摄，每招涵盖封面停拍中、高潮特效中、结束后复原 3 张）：
  - 奥义·赤红彗星：`00_项目管理/归档/交付截图/luiluu_t656/01_red_comet_cover.png`、`00_项目管理/归档/交付截图/luiluu_t656/01_red_comet_fx.png`、`00_项目管理/归档/交付截图/luiluu_t656/01_red_comet_after.png`
  - 奥义·彗星终焉：`00_项目管理/归档/交付截图/luiluu_t656/02_comet_finale_cover.png`、`00_项目管理/归档/交付截图/luiluu_t656/02_comet_finale_fx.png`、`00_项目管理/归档/交付截图/luiluu_t656/02_comet_finale_after.png`
  - 破棘灭尽旋·天：`00_项目管理/归档/交付截图/luiluu_t656/03_ruiner_dive_cover.png`、`00_项目管理/归档/交付截图/luiluu_t656/03_ruiner_dive_fx.png`、`00_项目管理/归档/交付截图/luiluu_t656/03_ruiner_dive_after.png`
  - 破棘灭尽旋·极：`00_项目管理/归档/交付截图/luiluu_t656/04_king_dive_cover.png`、`00_项目管理/归档/交付截图/luiluu_t656/04_king_dive_fx.png`、`00_项目管理/归档/交付截图/luiluu_t656/04_king_dive_after.png`
- 验证：
  - 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_fukong_ult_fx.tscn`（`--audio-driver Dummy`）：本机无头 `55/55` 通过；实机窗口带 12 张截图 `67/67` 通过（涵盖 4 封面＋16 特效加载与尺寸、西游档不挂载与零触发、天启篇层级校验、封面→4 段→退场时间轴、4 招端到端 `_play` 实播与收尾清零、普通技能不触发、`ENABLED` 回退开关与 `force_auto` 保护）。
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1322 个 `.gd`，0 个问题（退出码 0）。
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：99 个脚本，990 个函数都有（退出码 0）。
  - 云端选测（提交 `43a968c08a`，`ci/luiluu/t656`，基准 `2a0a348e43`）：196/196 场景、7 片全部通过，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46821161645 。
- 提交：`a281a223a`、`43a968c08`

## 交接板

- 下一步：可安排核查并由总装合并 `luiluu/t656`。
- 用户试玩说明：天启篇中芙空与咩咩子的四个大招（奥义·赤红彗星、奥义·彗星终焉、破棘灭尽旋·天、破棘灭尽旋·极）施放时现已有全屏封面切入与 4 段手绘战斗特效演出，一次性播完后恢复原战斗画面；西游档无变化。
- 需要用户决定：无。

## 进度账

- T656 芙空与咩咩子大招全屏演出接入：0% → 100%，4 张定稿可替换封面＋16 张 4 段手绘战斗特效层、`XTianqiFukongUltFx` 演出层与 `XBattleScene` 接线、专项测试（55/55 无头、67/67 含 12 张实机截图）及云端选测（196/196）全部通过。

## 可优化（流程／工具／效率）

- 已做：在 `03_再刷重制_Godot/07_开发环境/选测对照.json` 补登 `fukong_ult_art` 组（映射 `content/tianqi/fukong_ult/*`），将云端选测由整轮 880 场景（约 212 分钟额度）收窄至 185～196 场景（约 70～74 分钟额度）；回退只需删除该规则与分组两行。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleScene._ready` | 65 处战斗相关（`git grep -nE '[^[:alnum:]_]_ready[[:space:]]*\(' -- '*.gd'` 全仓 950 处，仅 `XBattleScene` 节点入树回调受影响） | 仅在 `dim` 与 `field` 之间新增 `_build_fukong_ult()`；西游档 `XTianqi.active` 为假直接返回 `null` 不建节点，天启篇仅挂载隐藏且 `MOUSE_FILTER_IGNORE` 的演出层，不影响原节点顺序与输入事件 |
| `XBattleScene._play` | 25 处战斗相关（`git grep -nE '[^[:alnum:]_]_play[[:space:]]*\(' -- '*.gd'` 全仓 69 处，含 `battle_scene.gd` 7 处及战斗测试 18 处） | 仅在 `XTianqiFukongUltFx.ult_action(logic, l)` 为真时（天启篇且芙空／咩咩子施放 4 个指定大招、非 `fast_fighting`、非默认 `force_auto`）播放一次性演出并在末尾 `stop()`；其余所有角色、技能、西游档与自动批测调用均直接跳过，原有流程与帧序零变化 |
| `XBattleScene._exit_tree` | 1 处（`git grep -nE '[^[:alnum:]_]_exit_tree[[:space:]]*\(' -- '*.gd'` 全仓 13 处，仅 `battle_scene.gd` 1 处） | 仅在 `_fukong_ult` 有效时兜底调用 `stop()` 清空纹理与显示状态，防止战斗中途退场残留，不影响 `_stream.finish()` 原收尾逻辑 |

## 本分支提交

- `a281a223a` T656：接入天启篇芙空与咩咩子四个大招全屏一次性演出（封面停拍＋4段手绘特效）
- `43a968c08` T656：选测对照补登 content/tianqi/fukong_ult/* 归入 fukong_ult_art 组，避免新增大招素材落整轮
