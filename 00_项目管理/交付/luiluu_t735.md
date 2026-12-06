# 交付：luiluu/t735

- 车道／工作者：大厅四阶卡 V1a（七图格罩导出器与通用验证器，返修 R1）／小A（Neon＋medium）
- 状态：可合并

## 变更记录草稿

## 2026-12-06 【小A·未经审查】大厅四阶七图格罩导出器与通用验证器（卡 V1a，含 R1 返修）（dev.待定）

- 新增无头导出脚本 `03_再刷重制_Godot/04_验证/大厅四阶/导出邻室格罩.gd`，只读生成后的七张直连地图（`Map018`/`Map040`/`Map132`/`Map187`/`Map195`/`Map224`/`Map225`）与 `Tilesets.json`，导出 `03_再刷重制_Godot/04_验证/大厅四阶/adjacent_geometry.json`（含 `size`、`layers`、`walk_rows`、`events`、`doors`、`water_cells`、`water_walk_cells`、`water_event_cells`、`water_support_cells`、`upper_cells`），并提供与 `MVTilemap._build_chunks()` 同口径的 `water_at()` 供 V1b 复用（闭合 P3-8）。R1 补齐 `Map225` 庆典迁出口 `EV70 (11,5)→(38,32)`（与 `fest_lobby.gd:155-162` 同口径）及原图涉水可踩支撑 `water_support_cells`。
- 新增纯 Python 标准库（零第三方依赖）通用验证器 `03_再刷重制_Godot/04_验证/大厅四阶/校验邻室四阶.py`：校验尺寸、满幅原点、可走格与事件格中心阈值（实心 `24×24` α≥0.9、桥格 `28×28` 覆盖≥75%，仅读 `ground`/`roots` 自身 alpha）、深渊只落非走格（桥格按 v0.5 规则以 `ground+roots` 合成判，与桥格支撑口径统一）、回门与落点实心、纯水格 `ground+roots` 整格 `48×48` 透明、P3-8 涉水交集格单一归属（原图有可踩支撑且 `ground+roots` 整格透明，或桥面≥75% 且边侧露 A1）、`upper_cells` 深渊提示（不判失败），以及 `Map132` 中轴 `x=8, y=1..12` 逐格报告与 `--self-test` 14 条夹具（含 P3-9 合成断桥阴性样本与 R1 全部返修用例）。
- 仅新增 `04_验证/大厅四阶/` 离线工具与数据，不改动游戏工程代码与西游／天启篇运行逻辑。
- 验证：导出器连跑两次逐字节一致（86,312 字节，SHA-256 `5ce0134769bb45987d55a673bb3ed9d8e6116fd4bfb55d891c306b9d7529dbed`）；`Map132` 与 `t733_geometry.json` 的 `exchange` 逐格一致（113 格、16 事件）；七图出入口（含 `Map225` 庆典迁出口 `(11,5)`）与回门坐标与设计稿 v0.5 第 3.2 节表逐项一致；`--self-test` 14/14 通过；按 P3-9 阴性样本口径验证 T732 旧 `Map132` 挖空中轴 `(8,6)` 精准定位失败退出 1；`发行空壳.py check` 退出 0。没跑云端：仅新增 `04_验证` 离线工具，未改工程 `.gd`。
- 提交：`4061d04cf`、`50c325c62`

## 交接板

- 下一步：卡 V1a 返修 R1 核查通过并合入 `main` 后，A1～A5 七图美术画卡可直接读取 `adjacent_geometry.json` 并用 `校验邻室四阶.py <MapID> <素材目录>` 自验；V1b 可直接复用 `导出邻室格罩.gd` 中的 `water_at()` 同口径判定。
- 用户试玩说明：无（离线格罩导出与验证工具，玩家不可见）。
- 需要用户决定：无。

## 进度账

- 大厅四阶卡 V1a（七图格罩导出器与通用验证器）：R1 返修闭合 P2×2、P3×1，五条验收（第五条按 P3-9 阴性样本口径）全部实测通过。

## 返修 R1 闭合对照

- **P2-1（纯水与涉水判据）**：
  - 纯水格 `water_pure` 改为要求 `ground+roots` 合成整格 `48×48` 透明（`alpha_is_all_zero(joined_a, c, TILE)`），拦住 `Map195 (0,0)` 外圈挡 75% 与 `roots` 遮水。
  - 涉水交集 `water_overlap` 透底分支改为同时要求 `c in water_support_cells`（原图有可踩支撑）且 `ground+roots` 整格 `48×48` 透明，拦住 `Map225 (5,7)` 无原支撑两层全透与 `(6,22)` `roots` 全遮水；同时使「`roots` 画桥、`ground` 留透／留边」真正落入桥面分支，自测显式断言 `water_overlap_transparent` 与 `water_overlap_bridge` 命中数。
- **P2-2（桥格深渊判据统一）**：第 6 步深渊检查对 `solid_targets` 看 `ground_a`，对 `effective_bridges` 按 v0.5 规则看 `joined_a`（`ground+roots` 合成），与第 5 步桥格支撑口径统一，`Map132 (5,5)` 桥格 `roots` 28×28 实心、`ground` 全透不再误报深渊。
- **P3-1（`Map225` 庆典迁出口）**：`导出邻室格罩.gd` 按 `fest_lobby.gd:155-162` 补录 `EV70 (11,5)→(38,32)`（`variant: "festival"`），排序键加入 `lobby_cell` 保证导出确定性。

## 验证

1. **验收①（逐字节一致）**：本机 Godot 4.7.2（`--headless --audio-driver Dummy --user-data-dir <隔离目录>`，跑前 `pgrep -x Godot` 为 0）连续执行两次 `导出邻室格罩.gd`，均零报错退出 0；两次输出均 86,312 字节，`cmp` 逐字节一致，SHA-256 均为 `5ce0134769bb45987d55a673bb3ed9d8e6116fd4bfb55d891c306b9d7529dbed`。
2. **验收②（Map132 与 t733 逐格一致）**：`adjacent_geometry.json` 中 `Map132` 的 `walk_rows`（113 格）与 `events`（16 事件）和 `luiluu/t733:03_再刷重制_Godot/04_验证/大厅四阶/t733_geometry.json` 的 `exchange` 节逐格、逐项完全一致。
3. **验收③（七图门表与 P3-8 统计）**：七图尺寸、图层配置、大厅出口（含 `Map225` 庆典迁出口 `(11,5)`）、落点、回门与大厅回落坐标与设计稿 v0.5 第 3.2／3.4 节表逐项一致：
   - `Map018`：`1104×1632`，walk=217，events=10，water=0，upper=18，出口 `EV12(3,6)→(17,8)`，回门 `(19,8)→(4,6)`
   - `Map040`：`1296×624`，walk=311，events=5，water=0，upper=8，出口 `EV13(25,6)→(4,7)`，回门 `(3,7)→(20,6)`
   - `Map132`：`816×816`，walk=113，events=16，water=0，upper=3，出口 `EV27(14,30)→(8,3)`，回门 `(8,1)→(14,29)`
   - `Map187`：`1104×816`，walk=332，events=106，water=96（`water∩walk=96`，`water∩event=96`，`water_support=96`），upper=0，出口 `EV37(25,16)→(1,9)`，回门 `(0,9)→(24,16)`
   - `Map195`：`2160×1584`，walk=885，events=22，water=411（交集 0，`water_support=0`），upper=145，出口 `EV29(3,16)→(43,14)`，回门 `(44,13..15)→(4,16)`
   - `Map224`：`912×1152`，walk=114，events=3，water=0，upper=7，出口 `EV66(7,5)→(9,18)`，回门 `(9,19)→(7,6)`
   - `Map225`：`2160×1680`，walk=679，events=29，water=226（`water∩walk=3`，`water∩event=18`，`water_support=3`），upper=0，出口 `EV70(17,5)→(38,32)` 与庆典迁出口 `EV70(11,5)→(38,32)`，回门 `(38..39,33)→(17,6)`
4. **验收④（`--self-test`）**：`python3 03_再刷重制_Godot/04_验证/大厅四阶/校验邻室四阶.py --self-test` 14/14 符合预期：
   - 通过例：`PASS_Map132_合规含upper提示`、`PASS_Map132_桥格roots实心ground全透`、`PASS_Map187_涉水交集双分支实命中`（实命中透底 48 格＋桥面留边 48 格）、`PASS_Map225_涉水原支撑透底与无支撑画桥`（透底 3 格＋桥面留边 18 格）。
   - 失败例：`FAIL_Map132_P3-9合成断桥(8,5)`、`FAIL_Map132_尺寸错误`、`FAIL_Map132_回门镂空(8,1)`、`FAIL_Map195_纯水格被填实`、`FAIL_Map195_纯水(0,0)外圈挡75%`、`FAIL_Map225_无原支撑(5,7)两层全透`、`FAIL_Map225_(6,22)roots全遮水`、`FAIL_Map187_涉水交集残缺`、`FAIL_Map132_桥格覆盖不足75%`、`FAIL_Map132_桥格两层全透报深渊`。
5. **验收⑤（按 P3-9 阴性样本口径）**：
   - 从 `luiluu/t733` 提取现有 `Map132` 三张 PNG 实跑 `校验邻室四阶.py Map132 <临时目录>`：中轴 `x=8, y=1..12` 实心 `12/12`，3×3 结界区 `9/9`，南墙 `y=13..16` 深渊 `0/68`，退出 0（确认旧图未断桥，按 P3-9 不能直接作阴性样本）。
   - 按 P3-9 要求复制旧图至临时目录并挖空 `Map132_ground.png` 中轴 `(8,6)` 整格作阴性样本再跑：中轴实心 `11/12`，精准定位 `(8,6)` 为 `ground24=0.0% joined28=0.0% FAIL`，报「可走/事件格中心 24×24 未达到实心」与「深渊（有效支撑层 α=0）落在了可走/事件/门格上」，退出码 `1`。
6. **门禁**：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` 退出 0；没跑云端（仅新增 `04_验证` 离线工具，未改工程 `.gd`）。

## 可优化（流程／工具／效率）

- 已做：`校验邻室四阶.py` 采用纯 Python 标准库（`zlib`＋`struct`）读写 8-bit PNG 与合成 alpha，不依赖 Pillow，在未装 PIL 的环境（如本机默认 Python 3.15 与 CI 容器）可直接运行（回退：直接删文件即可）。

## 动了的共用函数和开关

无

## 本分支提交

- `4061d04cf` T735 新增七图格罩导出器、adjacent_geometry.json 与通用验证器（卡 V1a）
- `43d88a81f` T735 补充卡 V1a 交付单
- `50c325c62` T735 返修 R1：修涉水与纯水判据、统一桥格深渊检查、补 Map225 庆典迁出口与自测
