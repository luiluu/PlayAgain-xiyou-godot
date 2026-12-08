# 交付：luiluu/t754

- 车道／工作者：T754 四阶利姆露现身漫画卡 5（素材压制、32.5 秒混音与全链路接线，甲档）／小A（Gemini 4 Neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-08 【小A·四阶漫画卡5·未经审查】四阶利姆露现身漫画 19 张 WebP 压制、32.5 秒混音与全链路接线（dev.待定）

- 压制并入仓 `content/rift4/` 全套 19 张 WebP（来源私密仓 `重制设定/美术定妆图/四阶漫画/` 18 张定稿原图按分镜 v0.3 §3.3 裁切缩放，加 Godot 引擎 `t=19.45s` 第 6 页弯框锁帧态 1:1 实拍渲染的 `1280×720` `rift4_mid_end.webp`）与 `README.md`；全部 19 份 `.webp.import` 随素材提交并强制 `compress/mode=1`（`compress/lossy_quality=0.85`、`mipmaps/generate=false`、`vram_texture=false`，严禁 VRAM `mode=2` 保三平台 `.pck` 逐字节一致），导入后 19 份 `.ctex` 实测仅 **2.01 MB**。
- 制作并入仓 32.50 秒立体声同步混音 `content/rift4/rift4_comic_sfx.ogg` 及 `.import`（复用工程实有 BGS `Darkness.ogg` 与 24 个 SE，44.1 kHz Vorbis 96 kbps，`loop=false`，精确对齐 D325 32.5 秒时间轴与 P9 末 `16.70–17.00s` 严格 `0.30s` 静音蓄力窗，峰值 `-1.23 dBFS`，导入 `.oggvorbisstr` 仅 **0.21 MB**；20 份素材导入总计 **2.21 MB**）。
- 完成全链路接线（严格遵循大厅 v0.5 §4.2／§4.7／§6.2「先 32.5 秒漫画 → 精准补播 → 后 9 秒实机变身」，并保留 T743 像素回退体 `transformLobby()`）：
  - `modes/xiyou/core/rift.gd`：`_rift4_event()` `CodexRift4.available()` 成立支（`indent=1`）补 3 条 355（`CodexRift4.play();` → `CodexRift4.replayMissed();` → `CodexRift4.transformLobby();`）；保留 `_rift4_pixel_body()` 既有 `223 → transformLobby → 101/401` 与 D325 `devour` 句。
  - `modes/xiyou/map/mv_script.gd`：`run()` 补 `CodexRift4.play();`、`CodexRift4.replayMissed();` 两条路由（均带 `_host_map_serial()` 空值安全换图取消保护，R1 同步加固 `transformLobby()`／`refreshLobby()` 与 `replayMissed()` 的 `has_method("show_message")` 守卫，防止 `CensusHost` 等无 `map_serial` 替身宿主报 `int(null)`），`eval_expr()` 移除 1001 行固定 `false` 占位改为 `XRift4Anim.available()`，新增 `_replay_rift4_missed()`（带 `XTianqi.active` 守卫，逐句参数对齐 `rift.gd:540–585`）。
  - `modes/xiyou/map/map_scene.gd`：新增 `play_rift4_anim()`（带 `XTianqi.active` 守卫，开播挂 `begin_stage4_hold()`，绑 `lobby_transform_prepare` 到 `stage4_transform_prepare()`，结尾不热切大厅不释放 BGM 凭据）与 `_cancel_rift4_anim()`（离图／退出清理）；顺修 T743 R1 P3-4（T753 P3-1）`_drop_stage4_hold()` 漏恢复 `hold.fx_paused`。
- 新增端到端联测专项 `tests/xiyou_rift4_anim.gd/.tscn/.gd.uid`；同步更新 `tests/xiyou_rimuru_rework.gd:133`、`tests/xiyou_lobby_corruption.gd`、`tests/xiyou_lobby_stage4_transform.gd`、`tests/xiyou_tianqi_e2e.gd:290`、`tests/xiyou_rift4_anim_player.gd`（补正式 OGG `audio_loaded==true` 正向断言）、`tests/xiyou_rift4_anim_fx.gd`（补清 `XAchievementPopup._stack`）。
- 玩家可见：西游档三阶进四阶隔次回到方桌大厅时，完整播放 32.5 秒利姆露现身动态漫画（含同步混音与早跳精准补播），随后无缝衔接 9 秒方桌大厅四阶实机变身演出。

## 交接板

- 下一步：cc 仅核查 R1 返修（`1e766b3bb`），通过后总装合入 `main` 并进入卡 6＋大厅四阶集成闸实机验收（含发行包加密 `.pck` 冒烟确认正式 `rift4_comic_sfx.ogg` 加载与安卓目标机显存实测）。
- 待交叉核查：R1 返修仅改 `mv_script.gd` 空值安全与 `xiyou_rift4_anim.gd` 替身宿主回归单测（`1e766b3bb`），按派单由 cc 只核这处返修；初版核查点（`56ca78406` 素材／混音／全链路接线／P3-1／10 张关键帧）维持原状。
- 用户试玩说明：西游档看完三阶徐凤年漫画后离开并再次回到方桌大厅，即可触发 32.5 秒利姆露现身动态漫画（支持 0.8s 后任意键跳过并精准补播未看全对白），播完后直接衔接 9 秒大厅四阶变身演出进入四阶大厅。天启篇全程零影响。
- 需要用户决定：无。

## 验证

| 验收项 | 实测结果 |
| --- | --- |
| 19 张 WebP＋`.import`（`compress/mode=1` 严禁 VRAM `mode=2`） | 19 张 WebP 尺寸与分镜 v0.3 §3.3 逐张一致（含 `1024²` RGBA `r2_mob`、`880²` RGBA `r6_settle`、`768²` RGBA `r2b_lurk`、`1024×512` `r5a/r5b_1～3` 与 Godot `t=19.45s` 弯框锁帧 1:1 实拍 `1280×720` `rift4_mid_end.webp`）；19 份 `.webp.import` 全员 `compress/mode=1`、`vram_texture=false`；导入产物 19 `.ctex` 合计 **2.01 MB**。 |
| 32.50s 混音 `rift4_comic_sfx.ogg`＋正向 `audio_loaded` 断言 | `ffprobe` 实测 `vorbis 44100 Hz 2ch duration=32.500000s`，49 个完整 OggS 页，峰值 `-1.23 dBFS`，P9 蓄力窗 `16.71–16.99s` 实测 `-120.0 dB` 全静，导入 `.oggvorbisstr` **0.21 MB**；`xiyou_rift4_anim_player` 与 `xiyou_rift4_anim` 均通过 `_load_optional_audio_safe(AUDIO_SFX)` 与 `audio_loaded == true` 正向断言。 |
| 全链路接线＋T743 P3-1 修复＋西游档隔离 | `xiyou_rift4_anim` 无头 **40/40**、带窗口实机 **41/41**（隔次进厅触发、自然播满 32.5s→9 秒变身→四阶大厅、早跳 15.0s 补播 4 句在变身前、晚跳 28.0s 补播 2 句、10.0s 离图回收、19 项逐缺阻断、P3-1 `_drop_stage4_hold` 恢复 `lobby_fx.is_processing()`、天启篇零泄漏）；`发行空壳.py check` 退出 0（102 脚本、1087 函数全过）；改动代码字符串禁用词扫描 0 处出现「西游档／启封／天启篇／大千世界」。 |
| 相关专项与工具回归（`pgrep -x Godot <= 4`、`--audio-driver Dummy`、临时 `HOME`、关测试模式） | `xiyou_rift4_anim` 无头 **40/40**／带窗口 **41/41**；`xiyou_rift4_anim_player` **110/110**；`xiyou_rift4_anim_fx` **40/40**；`xiyou_rimuru_rework` **908/908**；`xiyou_rift3_anim` **70/70**；`xiyou_lobby_corruption` **358/358**；`xiyou_lobby_stage4_transform` **90/90**；`xiyou_input_handled` **10/10**；`语法检查.py` 1376 文件 0 问题；`工具回归.py` **25/25** 全过；`回退开关覆盖.py` 退出 0（0 新增缺口）。 |
| 云端选测（R1 整轮） | **912/912 场景全过**：提交 `1e766b3bb9`（`ci-full/luiluu/t754`，整轮 16 片，最长一片 21.8 分钟），运行页 `https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48114603647`（仅 `xiyou_gojo.tscn` 并行偶发、单跑通过算过；总装上轮 run `48098196612` 唯一失败项 `xiyou_script_census.tscn` 已完全修复并通过）。 |
| R1 本机回归 | `xiyou_script_census` **31/31**（34 秒，4301 条脚本 0 未知、0 `SCRIPT ERROR`）；`xiyou_rift4_anim` **42/42**（含新增无 `map_serial` 替身宿主与空宿主 2 条回归断言）；`xiyou_rift4_anim_player` **110/110**；`xiyou_rift4_anim_fx` **40/40**；`xiyou_rimuru_rework` **908/908**；`xiyou_rift3_anim` **70/70**；`xiyou_lobby_corruption` **358/358**；`xiyou_lobby_stage4_transform` **90/90**（并行 rc=143 偶发，单独重跑通过，累计 1 次）；`xiyou_input_handled` **10/10**；`xiyou_tianqi_e2e` **60/60**；`语法检查.py` 1376 文件 0 问题；`工具回归.py` **25/25** 全过；`发行空壳.py check` 退出 0（102 脚本、1087 函数）。 |
| 端到端关键帧截图（10 张，存私密仓） | 目录 `/Users/kyo/Documents/xiyou-design-docs/重制设定/美术定妆图/四阶漫画/卡5/`，全部 1280×720 且零成就弹窗（已目检）：`01_s3_lobby_entry.png`、`02_comic_p1_whisper.png`、`03_comic_p5_78s_scythe_check.png`、`04_comic_p9_beelzebub.png`、`05_comic_p9b_1945s_bent.png`、`06_comic_p10_devour_s3.png`、`07_comic_p11c_stay_3line.png`、`08_transform_mid_45s.png`、`09_s4_lobby_final.png`、`10_early_skip_replay_on_s3.png`。 |
| 回应 T746 R1 复核报告 4 条观察 | ① P5 `7.8s` 抽帧实拍（`03_comic_p5_78s_scythe_check.png`）核实裂颅已完全盖住幕冠主体下半部，镰臂举起后主体原位无空洞穿帮；镰臂偏亮在暗影中有清晰骨刃轮廓未另改；② 已在 `xiyou_rift4_anim_player` 与 `xiyou_rift4_anim` 加入正式 OGG `audio_loaded == true` 正向断言（加密 `.pck` 发行包冒烟记入下一步由卡 6／发版前补测）；③ 截图夹具清 `XAchievementPopup._stack` 与 `map.ui` 弹窗，10 张截图全程零成就弹窗；④ 本分支全部提交尾注均写 `执行者: 小A`。 |

## R1 返修（2026-12-08）

- **问题来源**：总装合并时云端整轮（run `48098196612`，912 场景）唯一失败 `xiyou_script_census.tscn`，报错 `SCRIPT ERROR: Invalid call. Nonexistent 'int' constructor`。
- **根因**：`modes/xiyou/map/mv_script.gd` 第 158/160/166/168 行新增的 `int(interp.host.get("map_serial"))`，在普查替身 `CensusHost`（无 `map_serial` 属性，`Object.get()` 返回 `null`）下触发 Godot 4 `int(null)` 运行时错误，且 `CodexRift4.replayMissed` 分支无 `has_method` 守卫直接进入该路径。
- **修复内容（提交 `1e766b3bb`）**：
  - `modes/xiyou/map/mv_script.gd`：新增空值安全辅助 `MVScript._host_map_serial(host) -> int`（宿主无效或属性非 `int`/`float` 时统一返回 `-1`，绝不调用 `int(null)`）；`CodexRift4.play()`、`CodexRift4.replayMissed()` 与 `CodexRift4.transformLobby()` 统一改用 `_host_map_serial(interp.host)`；`CodexRift4.replayMissed()` 补齐 `interp.host.has_method("show_message")` 守卫（不满足时清空 `XRift4Anim.missed_lines` 且不崩）；`transformLobby()`／`refreshLobby()` 顺手补 `interp != null` 守卫。
  - **全文件排查**：逐处核查 `mv_script.gd` 全文所有 `Object.get()`、`interp.host` 属性读取与 `int()/float()/bool()` 强转（其余 `.get()` 均为带默认值的 `Dictionary.get()`，或如 261 行 `interp.get("common_id")` 已带 `!= null` 判空），确认无同类隐患。
  - `tests/xiyou_rift4_anim.gd`：新增 `_NoSerialHost`（无 `map_serial`）与 `_BareHost`（无任何方法与属性）两个替身宿主，补充 `replay.no_serial_host_safe` 与 `replay.bare_host_clears_without_crash` 两条回归断言（总计 42/42）。
- **验证结论**：本机 `xiyou_script_census` 31/31（34 秒、0 未知、0 `SCRIPT ERROR`）、上轮 9 套专项全部通过、`语法检查.py` 0 问题、`工具回归.py` 25/25、`发行空壳.py check` 通过；随后触发完整云端整轮（run `48114603647`，提交 `1e766b3bb9`，非 `--affected`），**912 个场景全部通过**（`xiyou_gojo.tscn` 并行偶发单跑通过）。
- **教训**：**新增 `mv_script` 路由必须在本机跑 `xiyou_script_census`**（`CensusHost` 仅实现有限宿主方法、无 `map_serial` 等 `XMapScene` 实例属性，测试里的自定义 MockHost 容易无意补齐字段而漏检）。

## 已知局限

- **P3-2（外部同图 `load_map` 异常打断未落自开关 A，原 T743 R1 复核第④点）**：正常游玩期间漫画与变身演出均锁全屏输入不可达；且 T743 既有回归测试 `tests/xiyou_lobby_stage4_transform.gd:740–780`（`_test_pixel_event_same_map_cancel`）已将「同图重定位打断后先落四阶、自动页重放一次且不重开变身演出、最后落自开关 A（`count("sense")==2, after_n==1`）」作为明确契约断言。因此本卡不擅动 T743 既有契约，保留现状并登记为已知局限。
- **发行包加密 `.pck` 内正式 OGG 冒烟**：`XRift4Anim._load_optional_audio_safe()` 已在未加密工程下通过正式 `rift4_comic_sfx.ogg` 正向断言；加密 `.pck` 下读 `.godot/imported` 的实机冒烟留待卡 6／补丁打包门禁一并确认。

## 进度账

- 四阶利姆露现身漫画卡 5（素材压制、32.5 秒混音与全链路接线）：0% → 100%，19 张 WebP＋32.50s OGG 全部入仓，漫画→补播→9 秒变身全链路端到端跑通并产出 10 张关键帧。

## 可优化（流程／工具／效率）

- 经验教训登记：新增 `mv_script.gd` 路由或改 `Object.get()` 宿主字段读取时，交付前必跑 `xiyou_script_census`（约 34 秒），避免替身宿主缺属性导致合并整轮才暴露。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XRift._rift4_event` | 4 处（`git grep -nE '[^[:alnum:]_]_rift4_event[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`） | 调用方 4 处逐处结论：`rift.gd:242` 地图事件注入点在西游档下正常拿到含 3 条 355 成立支的新事件；`rift.gd:588` 为定义本身；`xiyou_lobby_corruption.gd:995` 与 `xiyou_lobby_stage4_transform.gd:818` 均为双像素路径测试，已同步改由 `411 Else` 后定位像素支 `transformLobby` 并分别 358/358、90/90 全过。 |
| `XMapScene._drop_stage4_hold` | 4 处（`git grep -nE '[^[:alnum:]_]_drop_stage4_hold[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`） | 调用方 4 处逐处结论：`map_scene.gd:300`（`_exit_tree`）、`:471`（`load_map` 换图／同图重定位）、`:1716`（演出取消）与 `:1870`（定义本身）；补上恢复 `hold.fx_paused` 后，换图旧 `lobby_fx` 随后释放无副作用，同图重定位则精准恢复 `lobby_fx.set_process(true)`，已由 `xiyou_rift4_anim` `p3_1.drop_hold_restores_fx_process` 与 `xiyou_lobby_stage4_transform` 90/90 共同验证。 |
| `MVScript.eval_expr`（`CodexRift4.available()` 分支） | 28 处（`git grep -nE '[^[:alnum:]_]eval_expr[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`） | 调用方 28 处逐处结论：仅影响含 `CodexRift4.available()` 的表达式求值（其余 22 处无关）；`mv_event_core.gd:876/948` 与 `mv_script.gd:490` 为解释器核心入口，正常在西游档且 19 素材齐备时返回 `true`、天启篇／缺件／关开关返回 `false`；`xiyou_rimuru_rework.gd:140/142/153` 与新增 `xiyou_rift4_anim.gd` 均已同步验收通过。 |

## 本分支提交

- `56ca78406` T754 四阶利姆露漫画卡5：19 张 WebP 压制、32.5s 混音、全链路接线与 P3-1 修复（基线 `github/main 4866692fa` / `dev.1054`）
- `c7e95990a` T754 交付单：素材压制体积账、全链路实测与 10 张端到端关键帧登记
- `1e766b3bb` T754 R1 返修：mv_script CodexRift4 路由 map_serial 空值安全与普查回归
- R1 交付单补录提交（见 `git log`）
