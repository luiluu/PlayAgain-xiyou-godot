# 交付：luiluu/t761

- 车道／工作者：T761 四阶段音效修复（漫画 P11 死寂＋9 秒演出音效丢音与削波）／小A（Neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-09 【小A·T761·未经审查】四阶段漫画 P11 混音补齐与 9 秒演出发声池扩容限幅（dev.待定）

- 玩家可见：西游档大厅四阶段利姆露漫画尾段（P11）补齐轻快魔素收束、紫蓝余颤、轻风与碎纸尾音托底，消除长静音；四阶段 9 秒实机变身演出全部 21 条音效完整发声并经限幅防削波。
- **漫画 P11 段重混**（`03_再刷重制_Godot/01_Godot工程/content/rift4/rift4_comic_sfx.ogg`）：保留原轨 P1–P10（`0.0–21.8s`，含 P9 `16.70–17.00s` 蓄力静默窗），重混 P11（`21.8–32.5s`）；全部复用工程既有 SE（`Magic2`、`Starlight`、`Heal2`、`Flash1`、`Darkness1`、`Wind1`、`Wind2`、`Wind3`，未新增外部素材），补齐分镜 v0.1 §5／v0.3 P2-3 所列 `21.8s` 轻快魔素收束、`25.7s` 紫蓝余颤、`27.2s` 轻风拂动、`30.2s` 纸屑散尾音（衔接 D325 `30.9–32.5s` 碎纸收尾与柔淡出）及全段轻快魔素微风微响托底。实测 P11 在 `-50 dB` 阈值下 `>= 0.5s` 与 `>= 2.0s` 静音段均为 **0 处**；P11 响度对齐三阶漫画 P11（`rift3_comic_sfx.ogg` `21.8–30.5s`：`mean=-30.8 dB`、`max=-8.3 dB`、`I=-19.1 LUFS`、`TP=-8.3 dBFS`），四阶新版 P11 为 `mean=-28.0 dB`（差 `+2.8 dB`）、`max=-9.7 dB`（差 `-1.4 dB`）、`I=-23.3 LUFS`（差 `-4.2 dB`）、`TP=-9.7 dBFS`（差 `-1.4 dB`），全指标差值均 `<= 6 dB`。
- **9 秒演出发声池与限幅**（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/map/lobby_stage4_transform.gd:44-46,118-120,786-851,1074`）：由原 4 槽 `AudioStreamPlayer` 池改为按 cue 独立 `AudioStreamPlayer`（完整版 21 槽、简版 2 槽，跳过／取消／结束照旧全部立即停音），补回原先被挤掉的 `4.50s Crash`、`6.00s Earth4`、`6.00s Darkness1` 及多条 `Collapse`/`Break`；同步重平衡 21 条 cue 增益（降低 9 轨并发 `Collapse1～4` 叠底至 `0.24` 以凸显 `4.5s Crash` 与 `6.0s Earth4`），并通过专属子总线 `XiyouStage4Transform`（送入 `XiyouSE`，继续受玩家 SE 音量与静音控制）挂载 `AudioEffectHardLimiter`（`ceiling_db=-1.5`、`release=0.1`），离线实测未限幅 21 轨叠加 `True Peak=-1.3 dBFS`、经 `-1.5 dBFS` 限幅后 `True Peak=-1.5 dBFS <= -1.0 dBFS`。
- **9 秒演出提层/复原已释放对象修复（R1，对 cc 核查报告 P2）**（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/map/lobby_stage4_transform.gd:393-416`）：`_apply_lifts()`（原 `:402`）、`_restore_lifts()`（原 `:410`）及 `_lift()`（原 `:395`）改为先用 `is_instance_valid(row[0])` 判活再赋给 `CanvasItem` 有类型变量，消除演出中途被提层活节点提前释放时触发 `SCRIPT ERROR: Trying to assign invalid previously freed instance` 并中断后续存活节点提层/复原的问题；正常节点提层与复原行为不变。
- **隔离与体积**：仅改动西游档独占文件，天启篇零改动；`rift4_comic_sfx.ogg` 源体积增量 `+69,992 B`（`202,164 → 272,156 B`，`+68.4 KB`），Godot 导入产物 `.oggvorbisstr` 增量 `+69,884 B`（`215,843 → 285,727 B`，`+68.2 KB`），连同脚本增量 `+1,480 B`（`+1.4 KB`），热更补丁 `.pck` 预估总增量约 **`+70 KB`（`+0.07 MB`）**。
- **专项测试**（`03_再刷重制_Godot/01_Godot工程/tests/xiyou_lobby_stage4_transform.gd:350-388,763-838`）：新增 `natural.sfx_all_21_played`、`natural.sfx_limiter_bus`（21/21 发声与限幅总线），以及 R1 回归用例 `freed_lifted`（`freed_lifted.skip_after_freed`、`freed_lifted.same_map_cancel`、`freed_lifted.other_map_leave`：制造热切前释放＋热切后释放再跳过、同图重定位取消、跨图离图取消三种时序，确认 0 脚本错误且其余存活节点照常提层与复原；反向验证修复前稳定复现 `:402`/`:410` `SCRIPT ERROR` 且断言失败，修复后 `7/7 passed`、0 行 stderr）。

---

## 验收与前后对比数据（`ffmpeg volumedetect` + `ebur128` + `silencedetect`）

### 1. 漫画同步音轨 `content/rift4/rift4_comic_sfx.ogg`（32.50s，44.1 kHz 立体声 Vorbis 96kbps）

| 分段 | 起止(s) | 修复前 mean / max / I / TP | 修复后 mean / max / I / TP | 参照／判定 |
| --- | --- | --- | --- | --- |
| 全轨 | 0.0–32.5 | `-19.9 dB` / `-0.5 dB` / `-16.7 LUFS` / `-0.5 dBFS` | `-19.7 dB` / `-1.4 dB` / `-17.5 LUFS` / `-1.3 dBFS` | 正常，全轨无削波 |
| P1–P10 | 0.0–21.8 | `-18.2 dB` / `-0.5 dB` / `-16.6 LUFS` / `-0.5 dBFS` | `-18.2 dB` / `-1.4 dB` / `-16.7 LUFS` / `-1.3 dBFS` | 保留原混音（`I` 差 0.1 LU） |
| P9 蓄力静默窗 | 16.7–17.0 | `-90.3 dB` / `-65.7 dB` / `-70.0 LUFS` / `-65.7 dBFS` | `-76.2 dB` / `-56.9 dB` / `-70.0 LUFS` / `-56.8 dBFS` | 保留静默窗（`16.8–17.0s` `-91.0 dB`） |
| **P11 全段** | **21.8–32.5** | **`-43.9 dB` / `-18.0 dB` / `-33.6 LUFS` / `-17.9 dBFS`** | **`-28.0 dB` / `-9.7 dB` / `-23.3 LUFS` / `-9.7 dBFS`** | **对齐三阶 P11（差 `mean +2.8 / max -1.4 / I -4.2 / TP -1.4 dB`，全 `<= 6 dB`）** |
| P11a 魔素收束 | 21.8–24.3 | `-39.4 dB` / `-18.0 dB` / `-29.6 LUFS` / `-17.9 dBFS` | `-27.1 dB` / `-9.7 dB` / `-22.2 LUFS` / `-9.7 dBFS` | `21.8s` 轻快魔素收束清晰 |
| P11b 25.7s 余颤 | 24.3–27.3 | `-46.0 dB` / `-29.0 dB` / `-37.2 LUFS` / `-29.0 dBFS` | `-28.5 dB` / `-10.9 dB` / `-24.5 LUFS` / `-10.9 dBFS` | `25.7s` 紫蓝余颤清晰可闻（+18.1 dB） |
| P11c 27.2s 轻风 | 27.3–30.9 | `-48.4 dB` / `-22.8 dB` / `-34.9 LUFS` / `-22.8 dBFS` | `-28.8 dB` / `-10.6 dB` / `-23.4 LUFS` / `-10.6 dBFS` | `27.2s` 轻风＋微响托底连续 |
| P11d 30.2s 散尾 | 30.9–32.5 | `-48.4 dB` / `-25.3 dB` / `-38.5 LUFS` / `-25.1 dBFS` | `-27.3 dB` / `-10.4 dB` / `-22.4 LUFS` / `-10.4 dBFS` | `30.2s` 纸屑散尾音柔淡至 `32.5s` |
| 三阶参照 P11 | 21.8–30.5 | `rift3_comic_sfx.ogg`：`-30.8 dB` / `-8.3 dB` / `-19.1 LUFS` / `-8.3 dBFS` | — | 对照基线 |

- **P11 静音检测（`silencedetect=noise=-50dB`）**：
  - 修复前：`>= 2.0s` 死寂 **2 段**（`3.22s`、`3.20s`）；`>= 0.5s` 静音 **4 段**（合计 `8.95s` / `10.7s`）。
  - 修复后：`>= 2.0s` 死寂 **0 段**；`>= 0.5s` 静音 **0 段**（`-45 dB` / `-50 dB` / `-60 dB` 下 `>= 1.0s` 均为 **0 段**）。

### 2. 9 秒实机变身演出 `modes/xiyou/map/lobby_stage4_transform.gd`（`COLLAPSE_SEED=0x743`，共 21 条 cue）

| 方案 | 发声 / 丢弃 | 全程 mean / max / I / True Peak | 节拍②（3.2–6.0s）I / True Peak | 节拍③（6.0–8.2s）I / True Peak |
| --- | :---: | --- | --- | --- |
| 修复前：4 槽池（原增益） | 12 播 / 9 丢（含 `Crash`/`Earth4`/`Darkness1`） | `-16.5 dB` / `0.0 dB` / `-12.1 LUFS` / **`+0.7 dBFS`（削波）** | `-9.0 LUFS` / **`+0.7 dBFS`** | `-14.3 LUFS` / `-1.0 dBFS` |
| 对照：仅扩 21 槽不调增益（未限幅真值） | 21 播 / 0 丢 | `I = -7.60 LUFS` / **`True Peak = +6.20 dBFS`（严重削波）** | `-4.9 LUFS` / 削波 | `-9.8 LUFS` / 削波 |
| **修复后：21 独立槽＋重平衡（限幅前原混）** | **21 播 / 0 丢** | `-18.8 dB` / `-1.3 dB` / `-14.1 LUFS` / **`-1.3 dBFS`** | `-11.9 LUFS` / **`-1.3 dBFS`** | `-14.8 LUFS` / `-2.9 dBFS` |
| **修复后：21 独立槽＋子总线硬限幅（`-1.5 dBFS`）** | **21 播 / 0 丢** | **`-18.8 dB` / `-1.5 dB` / `-14.1 LUFS` / `-1.5 dBFS`** | **`-11.9 LUFS` / `-1.5 dBFS`** | **`-14.8 LUFS` / `-2.9 dBFS`** |

注：集成闸按帧步长实测 4 槽丢弃为 10/21 条、节拍②削波 `+0.4 dBFS`；离线精确时刻模拟 4 槽丢弃 9/21 条、削波 `+0.7 dBFS`，两者均包含 `4.50s Crash`、`6.00s Earth4`、`6.00s Darkness1` 等关键高潮音效被吞。修复后改为每条 cue 独立播放器，21/21 零丢弃且 True Peak 严格 `<= -1.5 dBFS <= -1.0 dBFS`。

### 3. 补丁体积增量报数

| 变动项（仓内相对路径） | 变更前 | 变更后 | 增量 | 说明 |
| --- | ---: | ---: | ---: | --- |
| `03_再刷重制_Godot/01_Godot工程/content/rift4/rift4_comic_sfx.ogg` | `202,164 B` | `272,156 B` | `+69,992 B` (`+68.4 KB`) | 源文件（P11 由 7.3s 死寂补齐为连续微响＋4 处事件） |
| 对应导入产物 `.godot/imported/rift4_comic_sfx.ogg-*.oggvorbisstr` | `215,843 B` | `285,727 B` | `+69,884 B` (`+68.2 KB`) | 实际入 `.pck` 资产 |
| `03_再刷重制_Godot/01_Godot工程/modes/xiyou/map/lobby_stage4_transform.gd` | `33,135 B` | `34,615 B` | `+1,480 B` (`+1.4 KB`) | 脚本增量（含 R1 提层/复原判活修复） |
| **热更补丁 `.pck` 预估净增量** | — | — | **约 `+70 KB`（`+0.07 MB`）** | 未新增外部素材；`.import` 无变更；天启篇零改动 |

---

## 交接板

- 下一步：交 cc 复核 T761 代码与音频指标后合入 `main`，进入四阶段出补丁流程。
- 用户试玩说明：西游档触发大厅四阶段利姆露漫画过场与 9 秒实机变身演出时，漫画 P11 对白期由轻快魔素收束／余颤／轻风／碎纸尾音连贯托底（无长死寂），9 秒变身全部 21 条音效完整发声且无削波。
- 需要用户决定：无。

## 进度账

- 无（四阶段集成闸第 4 项听音 P2×2 修复卡，不改动主表完成度）。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

无（未改动 `core/`、`battle/`、`skin/` 下已有函数与开关；仅改西游档独占资源 `content/rift4/rift4_comic_sfx.ogg`、`modes/xiyou/map/lobby_stage4_transform.gd` 与对应测试，天启篇零改动）。

## 验证

- **R1 云端整轮（`--mode full`，提交 `aacd61450`）**：**通过**（915/915 场景、16 分片全绿、**0 偶发** `flaky: []`，最长一片 20.7 分钟；运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48194371648 ）。
- **R1 本机 10 连跑（Godot 4.7.2，`--headless --audio-driver Dummy`，`-s res://tests/test_main_loop.gd`，同时 2 进程，独立临时 `HOME`，单次 `timeout 300`）**：
  - `res://tests/xiyou_lobby_stage4_transform.tscn`：**10/10 全干净**（均 `rc=0`、`95/95 passed`、`stderr_lines=0`、0 条 `SCRIPT ERROR`／`ERROR:`／`ObjectDB` 泄漏，单次耗时 `228.6–230.5s`）。
  - 反向验证 `--only=freed_lifted`：修复前稳定复现 `:402`/`:410` `SCRIPT ERROR` 且 `5/7`（2 项断言失败）；修复后 `7/7 passed`、0 行 stderr。
- **首轮本机专项（Godot 4.7.2，Dummy 音频，独立临时 `HOME`）**：
  - `res://tests/xiyou_rift4_anim.tscn`：`42/42 passed`
  - `res://tests/xiyou_rift4_anim_player.tscn`：`110/110 passed`
  - `res://tests/xiyou_rift4_anim_fx.tscn`：`40/40 passed`
  - 首轮云端整轮（提交 `3fa06b2b9`）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48184859931
- **静态与门禁**：`语法检查.py --base main` 退出码 `0`（1380 个 `.gd`、0 问题）；`发行空壳.py check` 退出码 `0`（102 脚本、1087 函数全齐）；`工具回归.py` 退出码 `0`（25/25 全部通过）；`交付自检.py` 退出码 `0`。

## 本分支提交

- `3fa06b2b9` T761 修复四阶段漫画 P11 死寂与 9 秒演出音效丢音削波
- `1c658e9f6` T761 交付单：漫画 P11 混音与 9 秒演出音效修复、云端整轮通过
- `aacd61450` T761 R1 修复四阶段变身演出提层/复原已释放对象脚本错误
