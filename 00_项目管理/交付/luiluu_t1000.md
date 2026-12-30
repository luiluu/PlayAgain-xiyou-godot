# 交付：luiluu/t1000

- 车道／工作者：T1000 西游档冻结／小A（gemini-4-neon high）
- 状态：进行中（第 1 任会话因触发上下文压缩，按公共规矩 v1.15 第 3 条停手线 WIP 提交交接）

## 变更记录草稿

### 2026-12-30 【小A·T1000·未经审查】T1000 西游档冻结：推留底分支、西游专用测试移出默认整套与门槛改手动（dev.待定，进行中）

- 依据 D572（Kyo 12-30：西游档不再更新）与 `xiyou-design-docs/协作交接/核查报告/T970_西游档独有清单.md`，以及协调 `msg_9020231e9a40` 裁定执行。
- **已完成 1（西游留底分支已核查安全并推送远端 `github`）**：
  - `xiyou-final` → `43966fb13a22ce16aa141156a5f39667ddabd9ff`（线上 0.06.02 / `dev.904`，原 `github/patch/v0.04`，核对 `build_info.json` 与 `核查报告/圣诞装备八维追查.md` 确认）。
  - `xiyou-final-0603` → `fa52e477323f88d3bcdc6e9a2d7f09f5cc63af14`（按协调选 B，在临时 `--shared` 副本中以 `rel-0603-gates` `592d19aaa` 为底无冲突 cherry-pick T851 `80a6bce0d` 标题设置页屏蔽掉落闪退修复；提交说明写明「留底，没发过、没走发版流程」；实跑 Godot `--import` 退出 0 且 0 SCRIPT ERROR、`res://tests/xiyou_title_options.tscn` 过 `118/118`；`rel-0603-patch` / `rel-0603-main` / `rel-0603-gates` 三棵工作树原样未动，临时副本已清理）。
  - 安全检查：`43966fb13` 与 `fa52e4773` 均无 `.pem`/`.key`/`save_seal_key`/`pck_encryption_key`/财务源码/兑换码明文（`redeem_codes.json` 仅哈希、`honghuang_redeem.json` 为空数组，`BEGIN PRIVATE KEY` 仅存于单测 mock），`TA07`（`5c33fa421`）均不在祖先链中；未碰发版密钥目录与玩家频道。两个分支仅留底，不合回主线。
- **已完成 2（全量 1,078 场测试分类与西游专用测试清单落盘）**：
  - 新增唯一来源清单 `03_再刷重制_Godot/07_开发环境/西游专用测试.json`：
    - 全库共 **1,078 场**（`云端测试耗时.json` 种子耗时和 10,686.2s）。
    - **移出默认整套 200 场**（种子耗时和 7,634.2s，占 71.4%）：原版批量对照 100 场 + 西游独有玩法 99 场 + 西游逐字节锁 1 场（`t892_west_diff.tscn`）。
    - **保留在默认整套 878 场**（种子耗时和 3,052.0s，占 28.6%）：含全部 `xiyou_tianqi_*` / `tianqi_*` 及全部共用底子（战斗伤害公式、状态、回合、地图事件解释器、存档、读档、界面）。
    - **拿不准暂留（`borderlineKept`）30 场**：已在 `西游专用测试.json` 中逐场写明理由。
  - 手动入口：
    - `并行测试.py`：默认跳过 `西游专用测试.json`；提供 `--include-xiyou`（全 1,078 场）、`--xiyou-only`（仅 200 场）及环境变量 `XIYOU_INCLUDE_LEGACY_TESTS=1`；点名跑单场不受影响。
    - `云端选测.py` 与 `.github/workflows/godot-tests.yml`：默认 `full` 跑 878 场；提供手动模式 `xiyou_only`（分支前缀 `ci-xiyou/`）与 `all`（`--full --include-xiyou`，分支前缀 `ci-all/`）。
    - `选测.py`：`--affected` 默认跳过 `西游专用测试.json` 中的旧测试（除非本轮直接改动该测试文件，或 `XIYOU_INCLUDE_LEGACY_TESTS=1`）。
- **已完成 3（检查脚本、交付门禁、发行空壳门槛改手动）**：
  - `03_再刷重制_Godot/07_开发环境/检查.sh`：新增 `--xiyou-gates`（`CHECK_XIYOU_GATES=1`）、`--include-xiyou`、`--xiyou-only`；`发行空壳.py check` 移至 `--xiyou-gates` 下；`探针登记检查.py`、`补跑事件状态探针.py`、`共性参照验收.py`、`事件空绿扫描.py --check` 移至 `--oracle` 下；启封自身存档检查（`天启篇存档登记.py`、`随机守卫.py`、`切档缓存登记.py`）、`测试导出过滤.py`、`测试发行预设排除检查.py`、`内容覆盖检查.py`、`天启篇数据校验.py` 全部保持默认必跑。
  - `03_再刷重制_Godot/07_开发环境/交付门禁.py`：`shell_check`（`发行空壳.py check`）改由 `XIYOU_RELEASE_STUB_GATE=1` 手动开启。
  - `03_再刷重制_Godot/07_开发环境/交付自检.py` 与 `00_项目管理/交付/README.md`：更新提示，去除默认的 `发行空壳 check 退出码 0` 强制要求。
  - `03_再刷重制_Godot/07_开发环境/测试发行空壳.py`：4 条针对真实工程的 `发行空壳.py check` / `suspects()` 断言改由 `CHECK_XIYOU_GATES=1` 控制，保留全部合成夹具单测；`发行空壳.py`、`发行空壳特例.json` 与 `export_presets.cfg` 排除表原样保留给 T971。
  - 未删除任何西游代码与素材（`03_再刷重制_Godot/01_Godot工程/` 零改动）。
- **已跑单测**：
  - `python3 03_再刷重制_Godot/07_开发环境/测试交付自检.py`：44/44 OK。
  - `python3 03_再刷重制_Godot/07_开发环境/测试发行空壳.py`：34 tests（30 passed，4 skipped），OK。

## 接手清单（供下一任会话继续完成）

1. **补齐并跑通工具单测与回归**：
   - 更新 `03_再刷重制_Godot/07_开发环境/测试选测.py`：
     - `CheckerTests.test_default_runs_everything`（约 L1689）改为传 `('--oracle', '--release-keys', '--xiyou-gates')`。
     - 新增测试验证：默认 `检查.sh`（不带 `--oracle`/`--xiyou-gates`）跳过 `发行空壳.py`、`探针登记检查.py`、`补跑事件状态探针.py`、`共性参照验收.py`、`事件空绿扫描.py`，同时仍运行启封与共用检查；`--include-xiyou` / `--xiyou-only` 透传到 `并行测试.py` 与 `云端选测.py`；真实仓 `西游专用测试.json` 完整性（200 场均存在于 `tests/*.tscn`、不含任何 `xiyou_tianqi_*`/`tianqi_*`、`borderlineKept` 与 `scenes` 不相交且均存在）；`选测.py` 过滤旧西游场但保留直接修改场和 `XIYOU_INCLUDE_LEGACY_TESTS=1`。
   - 更新 `03_再刷重制_Godot/07_开发环境/测试交付自检.py`：新增单测验证 `交付门禁.gates()` 默认跳过 `shell_check`，设 `XIYOU_RELEASE_STUB_GATE=1` 时生效拦阻。
   - 跑通 `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`、`python3 03_再刷重制_Godot/07_开发环境/测试选测.py` 及 `CHECK_XIYOU_GATES=1 python3 03_再刷重制_Godot/07_开发环境/测试发行空壳.py`，全部退出码 0。
2. **三处共用代码故意弄坏验证（验收 2）**：
   - 挑三处共用底子（如 `modes/xiyou/core/damage.gd`、`modes/xiyou/core/mv_event_core.gd` 或 `mv_script.gd`、`modes/xiyou/core/xsave.gd`），分别故意改坏，用 `占槽.py --label T1000-mutN -- perl -e "alarm 300; exec @ARGV" -- 03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 -s res://tests/test_main_loop.gd res://tests/<保留场>.tscn`（配合临时 `HOME`）证明保留的默认测试抓得出失败，随即还原并复测通过，确认 `git diff -- 03_再刷重制_Godot/01_Godot工程/` 为空。
3. **云端跑启封+共用默认整套（验收 1）并对比耗时**：
   - 提交后先 `gh run list --workflow godot-tests.yml --limit 5` 确认无其他 `ci-full/` 在跑，再用 `python3 03_再刷重制_Godot/07_开发环境/云端选测.py run --full` 推 `ci-full/luiluu/t1000`，前台等完确认 878 场全绿。
   - 已采集改前基线供对比：
     - `eee7a88f3`（1229b 全绿，run `52628535972`）：1,074 场，16 分片，最长分片 2,030.4s（33.8 min），累计 `testSeconds` 42,440s，总墙钟 38m17s。
     - `bb36ff4f0`（1230a，run `52705246185`）：1,078 场，16 分片，最长分片 1,687.5s（28.1 min），累计 `testSeconds` 39,912s，总墙钟 34m36s。
     - 本地估算（`云端选测.py estimate`）：改后默认 `full` 878 场、8 分片、预计约 92 计费分钟（墙钟约 13 min）；手动 `xiyou_only` 200 场、16 分片；手动 `all` 1,078 场、16 分片。
   - 记录实际 run 链接、分片数、最长分片、总墙钟、`testSeconds`，收完删远端 `ci-full/luiluu/t1000` 分支。
4. **收尾交付**：
   - 把本交付单补全（贴云端 run 链接、前后对比表、附或索引 `西游专用测试.json` 200 场移出理由与 30 场暂留清单、三处破坏验证记录、下方建议协调更新的规则文件清单），状态改为 `可合并`。
   - 跑 `python3 03_再刷重制_Godot/07_开发环境/交付自检.py` 到退出码 0，推送 `luiluu/t1000` 并回执。

## 建议协调后续同步修改的规则文件（本车道按规矩未碰）

- `AGENTS.md`：去掉「改到原版移植来的底层逻辑时加跑 `--oracle` 对照」与西游零差强约束表述（按 D572 西游冻结口径收口）。
- `00_项目管理/规则/车道须知.md`、`00_项目管理/规则/进度审查与验证.md`、`00_项目管理/规则/多会话并行.md`：更新默认整套为 878 场（西游专用 200 场移至手动入口 `--xiyou-only` / `--include-xiyou`），标明 `发行空壳.py check` 与 MV 探针/原版对照均已改为手动门槛（`--xiyou-gates` / `--oracle`）。
- `xiyou-design-docs/协作交接/公共规矩_v1.md`（私密仓）：如需同步第 2 条关于西游档冻结与测试范围说明，由协调统一改并升版本号。

## 交接板

- 下一步：由接续会话完成工具单测、三处共用代码破坏验证、云端 878 场全绿验收与交付自检。
- 用户试玩说明：无（仅测试与工程流程，未改游戏玩法）。
- 需要用户决定：无。

## 进度账

- T1000 西游档冻结：0% → 65%（第 1 项留底分支 100% 完成并推送；第 2、3 项清单与脚本改造已落盘；待补单测、三处破坏验证与云端整套全绿）。

## 可优化（流程／工具／效率）

- 已做：通过唯一清单 `03_再刷重制_Godot/07_开发环境/西游专用测试.json` 驱动 `并行测试.py`、`云端选测.py`、`选测.py`、`检查.sh` 统一排除 200 场西游专用测试（预计云端默认整套用时从 ~35 分钟降至 ~13 分钟、计费分钟从 ~665 降至 ~92），保留单参数一键回退/手动执行（`--include-xiyou` / `--xiyou-only` / `XIYOU_INCLUDE_LEGACY_TESTS=1`），且不动 `.tscn` 路径，零合并冲突风险。

## 动了的共用函数和开关

无（未改 `03_再刷重制_Godot/01_Godot工程/` 下任何脚本或素材）。

## 本分支提交

- WIP 提交（见本分支最新提交）：T1000 留底分支记录、西游专用测试清单（200 场移出 + 30 场暂留）与检查/门禁/云端脚本改动落盘。
