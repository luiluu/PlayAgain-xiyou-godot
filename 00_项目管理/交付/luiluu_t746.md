# 交付：luiluu/t746

- 车道／工作者：T746 四阶利姆露现身漫画卡 4（播放器 XRift4Anim 骨架＋实时特效，甲档）／小A（Gemini 4 Neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-08 【ag·四阶漫画卡4·未经审查】四阶利姆露现身漫画播放器 XRift4Anim 骨架与实时特效（dev.待定）

- 新增独立播放器 `modes/xiyou/ui/rift4_anim.gd`（`class_name XRift4Anim extends CanvasLayer`，层级 88，零改动 `rift3_anim.gd`），直接复用 `modes/xiyou/ui/shaders/comic_halftone.gdshader`（运行时通过 `ShaderMaterial` 设参，不改三阶默认）。
- 实现 D325 定稿 32.5 秒（P1～P10 与 18.5s 预载点不变、P11 顺延 +1.0s）、7 幕画页、15 格四段状态机与实时特效：
  - **P1（0.0–2.6s）**：实机大厅微弹收束进左格 `(48,56,560×440)`、网点 Shader `0→1`、缓推 `1.00×→1.04×`＋漩涡冰蓝暗流；
  - **P3（4.3–6.0s）**：主题①格框蚀融扭曲（动态黑紫／冰蓝粘稠浆脉沿白框波折蠕动、右格倾斜下沉 14px）；
  - **P4（6.0–7.3s）**：程序矢量暗紫深渊底（零拉伸 `1024×256`）＋`(160,250,960×220)` 裁剪羽化限定裂隙窗＋D317 幕冠深渊层（`600²` 基准、峰值 `0.844× < 1.00×`、整体 35% 亮度、按 `T726_R2_眼带标注.json` 映射坐标在 `6.2–6.8s` 从左到右逐只加法点亮全部 11 只群眼）＋3 块 `1.00×` 碎格；
  - **P5（7.3–9.2s）**：裂颅 `R2a` 破框出格急放（`0.86×→1.14×`、末 `0.25s` 顿帧）＋格内幕冠背景层（`400²` 基准、峰值 `0.547× < 1.00×`、不随震屏放大）；
  - **P7（10.1–10.9s）**：`AtlasTexture` 复用裂颅七横眼带 `(256,224,512×114)`、急推上限严格锁定 `1.10×`、首 2 帧反色闪、留白无叠字；
  - **P9（14.5–17.0s）**：4 张递进特写（`R5a`→`R5b-1～3`）＋掌心细锐加法暴食黑蓝旋涡＋全片唯一亮金瞳 `#F2C94C` 十字星芒＋末 `0.30s` 静音蓄力；
  - **P10（19.5–21.8s）**：无全屏不透明底板，8 块无缝锯齿径向残页向心旋转吸入奇点露出底层真实 `Map004`＋暴食坍缩环＋`R6` 透明收势前景＋96 粒碎页粒子；
  - **P11（21.8–32.5s）**：左侧破边微笑残格（右下保宽完整露出 `R5c` 史莱姆彩蛋）＋右侧 `676×280` 尖尾气泡（高 `224px`、26px 字号、D325 显式 2/2/3 行语义断行、冰蓝竖条常驻名签）＋`25.7s` 紫蓝框边微闪严禁染正文＋P11c 南向青蓝黑炎微尘＋P11d 20 粒碎纸粒子（全树粒子 `96 + 20 = 116 <= 120`）＋`#DCDCE0` 收尾条。
- 对齐大厅四阶 v0.5 与 T743（`5dfce0618`）契约：预载信号命名为 `lobby_transform_prepare`，于 `t = 18.5s`（P9b 全屏遮挡期）仅发一次，并加进 P10 露底前与早跳黑幕全满撤罩前两道防漏闸（严格幂等，绝不重发）。不改 T743 的文件；素材裁切压缩、混音与事件／大厅／BGM 全接线留给卡 5。
- 19 项 `REQUIRED_ASSETS` 守卫（精确覆盖 #1～#19 含 `rift4_mid_end.webp`、`rift4_r5c_portrait.webp`、`rift4_r2b_lurk.webp`），可选音轨 `rift4_comic_sfx.ogg` 不在必备清单内、缺失静音续播不回退不报错；加 `XTianqi.active` 守卫（天启篇下 `available()` 恒 `false`、`play()` 含占位模式恒返 `null`）。
- 按 D325 定稿更新 `modes/xiyou/core/rift.gd` `RIFT4_LINES["devour"]` 为「刚才的化形怪我已经顺手收进了胃袋。这片漩涡的魔素还在翻涌，放着不管可不行。」；全片 12 处叠字落定为 P2 `嗡——`、P3 `滋啦！`、P4 `崩！`、P5 `吼——！`、P6 `唰！`、P7 留白、P8 `呼——！`、P8a `嗤！`、P8b `嘎吱！`、P9 `隆隆——！`、P9a `轰——！`、P9b `咻！`、P10 `吞`。
- 新增专项单测 `tests/xiyou_rift4_anim_player.gd/.tscn` 与 `tests/xiyou_rift4_anim_fx.gd/.tscn`（含 `.gd.uid`）。
- 玩家可见：西游档利姆露四阶过场中「刚才那只化形怪」文案统一为「刚才的化形怪」（四阶漫画播放器已就绪，待卡 5 接入正式素材与事件后开放）。

## 交接板

- 下一步：卡 4 R1 返修已完成（逐条闭环小o `T746_核查报告.md` P2×2＋P3×4），交由小o 复核；合并后由卡 5 完成 `content/rift4/` 19 份 WebP 裁切压缩（含 P9b 末帧 `rift4_mid_end.webp` 1:1 正式合成验收）、32.5s OGG 混音，以及在 `rift.gd`／`mv_script.gd`／`map_scene.gd` 接通 `CodexRift4.play()`／`replayMissed()`／`transformLobby()` 与 T743 `begin_stage4_hold()`／`stage4_transform_prepare()`（并做三阶大厅起跑→漫画结束＋补播→T743 九秒变身端到端联测）。
- 待交叉核查：请小o（甲档换家复核）重点复核 R1 闭环的 6 项改动：① P2-1 P5 幕冠 `P5_MUGUAN_STAGE_RECT (614,26,400×400)`、独立镰臂举起（`+4°→-26°`）与裂颅左下→右上扑近逐拍遮挡（入场 11/11 眼可见→末拍 4/11 眼＋镰尖）；② P2-2 `SINGULARITY_CENTER == P10_SINGULARITY == (702,512)` 零跳位衔接与 P9a/P9b 格框真实向心凹弯（末 0.15s 锁帧移交 P10）；③ P3-1 P7 `P7_FLASH_SEC = 2.0/60.0` 60 Hz 首 2 帧纯黑白反色闪（`bw_mode=1.0`）；④ P3-2 `_load_optional_audio_safe()` 缺失／坏 `.import` 缓存／坏裸 OGG 静音零报错；⑤ P3-3 截图夹具三阶大厅留底；⑥ P3-4 缺件断言隔离与真实文件一致性。
- 用户试玩说明：本卡为卡 4 播放器骨架（尚未入仓 `content/rift4/` 正式素材，实机仍安全回退像素过场）；首轮 10 张与 R1 重出 12 张关键帧截图已存至私密仓 `/Users/kyo/Documents/xiyou-design-docs/重制设定/美术定妆图/四阶漫画/卡4_播放器/` 及 `R1/` 供目检。
- 需要用户决定：无（D325 文字、断行与 32.5s 时长均已拍板）。

## 验证

| 验收项（分镜 v0.3 §8 卡 4＋大厅 v0.5＋D325） | 实测结果 |
| --- | --- |
| 独立 `rift4_anim.gd`（零改 `rift3_anim.gd`）＋复用 `comic_halftone.gdshader` | `git diff -- modes/xiyou/ui/rift3_anim.gd modes/xiyou/ui/shaders/comic_halftone.gdshader` 均为空；`xiyou_rift3_anim_player` 83/83、`xiyou_rift3_anim_fx` 37/37 零回归；`xiyou_rift4_anim_fx` 校验 `SHADER_HALFTONE` 同路径且 GUI 下 P1 半调网点对比度与去饱和断言通过。 |
| P4 程序矢量深渊底＋`(160,250,960×220)` 限定裂隙窗 | `xiyou_rift4_anim_fx` 实测 `_pg2_p4_abyss_bg.visible == true`、`_pg2_p4_rift_window.get_rect() == Rect2(160, 250, 960, 220)` 且 `clip_contents == true`，未拉伸 `1024×256` 铺满全屏（见截图 `03_p4_abyss_muguan_eyes.png`）。 |
| P4／P5 幕冠深渊层群眼逐只点亮 | `xiyou_rift4_anim_fx` 实测 `6.10s` 点亮 0 眼 → `6.50s` 点亮 4～8 眼（渐进）→ `6.95s` 全部 11 眼点亮且 P4 峰值缩放 `0.844× < 1.00×`；P5 幕冠裁入格内区、峰值 `0.547× < 1.00×`、不随震屏放大（见截图 `03`、`04`）。 |
| P7 `1.10×` 急推上限＋留白 | `xiyou_rift4_anim_fx` 实测 `10.12s` 首 2 帧反色闪且 `active_sfx_ids == []`；`10.89s` 峰值 `p7_zoom <= 1.1001`、裁切带 `512×114 >= 480×108`（见截图 `05_p7_eyes_zoom_cap.png`）。 |
| P10 径向吞页（≤120 粒子） | `xiyou_rift4_anim_fx` 全树遍历 `CPUParticles2D`/`GPUParticles2D` 合计 `96 + 20 = 116 <= 120`；无不透明底板；8 块无缝锯齿径向残页向心坍缩，GUI 同帧比对 `21.79s` 隐藏碎屑后与底层真大厅差值 `< 0.005`（带飘散碎屑 `< 0.12`，见截图 `08_p10_radial_devour.png`）。 |
| 预载信号 `lobby_transform_prepare` 与进 P10／早跳防漏闸（v0.5＋T743 契约） | `xiyou_rift4_anim_player` 实测：`18.4s` 未发 → `18.8s` 仅发 1 次；从 `10.0s` 大步直跳 `19.6s` 在隐藏 `_mid_layer` 与显露 `_p10_layer` 之前同步补发 1 次；`1.0s`/`15.0s`/`18.0s` 早跳于黑幕 `fade==1.0` 撤罩前补发 1 次；`18.55s`/`28.0s` 晚跳与自然播满 `32.5s` 计数均严格为 1。 |
| 19 项 `REQUIRED_ASSETS` 守卫＋OGG 缺失静音续播 | `xiyou_rift4_anim_player` 实测：`REQUIRED_ASSETS.size() == 19`（含 #16 尾帧、#18 微笑像、#19 幕冠，不含 OGG）；逐个缺任一项返回 `false`；缺 OGG 时 `available() == true`、`audio_loaded == false` 且正常播完零报错。 |
| D325 定稿文字、12 叠字、26px 显式断行与 32.5s 总长 | `xiyou_rift4_anim_player` 实测 12 处叠字逐字精确、14 独立汉字跨格零重字、P7 留白、`rift.gd` `devour` 已更新、无硬编码台词、`sense/devour/stay` 实机 `get_line_count()` 严格为 `2 / 2 / 3` 行（26px、零劈词、不遮挡，见截图 `09`、`10`）、总长 `32.5s` 及跳过补播临界阈值全过。 |
| 西游档专属（`XTianqi.active` 零泄漏）＋`发行空壳.py check` | `xiyou_rift4_anim_player` 实测天启状态（资产全齐＋开关全开）下 `available() == false`、`play()` 及 `play(..., true)` 均返回 `null`；`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` 退出码 0（102 脚本、1087 函数全过）。 |
| 本地专项单测与工具回归（Godot 均满足 `pgrep -x Godot <= 4`、`--audio-driver Dummy`、临时 `HOME`、测试模式关） | `xiyou_rift4_anim_player` 无头 **102/102**；`xiyou_rift4_anim_fx` 无头 **36/36**、带窗口实机＋真图夹具 **48/48**；`xiyou_rift3_anim_player` **83/83**、`xiyou_rift3_anim_fx` **37/37**；`xiyou_rimuru_rework --no-bench` **87/87**；`xiyou_input_handled` **10/10**；`语法检查.py` 1372 文件 0 问题；`工具回归.py` 24/24 全过。 |
| 云端选测 | https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48044046528 （基准 `e2336edeb6`，62 场景分 9 片）：**61/62 通过**（含 `xiyou_rift4_anim_player`、`xiyou_rift4_anim_fx`、`xiyou_rift3_anim*`、`xiyou_rimuru_rework` 908/908、`xiyou_input_handled`、`xiyou_event_compare*`、`xiyou_lobby_corruption`、`xiyou_tianqi_*` 全绿）；唯一失败 `xiyou_honghuang_monument.tscn`（66/67，`FAIL rollback.stage3_decay_restored [0, 5]`）为 `main` 既有问题（四阶大厅美术隐藏 `_decay_furniture_node` 导致 `decay_furniture_count()==0`），本分支未触及 `lobby_corruption.gd` 或洪荒碑相关代码。 |
| 关键帧截图（10 张 ≥ 6 张，存私密仓） | 目录 `/Users/kyo/Documents/xiyou-design-docs/重制设定/美术定妆图/四阶漫画/卡4_播放器/`：`01_p1_halftone_whisper.png`、`02_p3_frame_melt.png`、`03_p4_abyss_muguan_eyes.png`、`04_p5_breakout_muguan_bg.png`、`05_p7_eyes_zoom_cap.png`、`06_p9_beelzebub_gold_eye.png`、`07_p9b_singularity_prepare.png`、`08_p10_radial_devour.png`、`09_p11a_smile_slime_sense.png`、`10_p11c_stay_3line_motes.png`（全部目检通过，金瞳星芒／奇点汇聚／史莱姆彩蛋露全／26px 显式断行无遮挡）。 |

## 进度账

- 四阶利姆露现身漫画卡 4（播放器骨架＋实时特效）：0% → 100%，`XRift4Anim` 独立实现、实时特效、预载信号防漏闸、D325 文案断行、两套专项与 10 张关键帧均已实测通过。

## 可优化（流程／工具／效率）

- 建议：`tests/xiyou_honghuang_monument.gd:440` 的 `rollback.stage3_decay_restored` 在主线四阶大厅贴图启用后会因 `_decay_furniture_node` 隐藏报 `[0, 5]` 失败，建议由大厅四阶或洪荒碑车道对齐阶段条件后修复（不在本卡范围）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 6 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XRift.RIFT4_LINES["devour"]`（通过 `XRift.rift4_line` 读取） | 6 处（`git grep -nE '[^[:alnum:]_]RIFT4_LINES\b\|[^[:alnum:]_]rift4_line[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd' '03_再刷重制_Godot/01_Godot工程/**/*.gd'`） | 调用方 6 处逐处结论：`rift.gd:535` 定义本身签名与返回格式不变；`rift.gd:573/575/577` 像素过场事件体直接受益于 D325 删去「那只」的单复数兼容定稿；`rift4_anim.gd:478` 与 `xiyou_rift4_anim_player.gd:176` 均为本卡新增，按 D325 新句验收；`xiyou_rimuru_rework` 全量 908/908 通过零影响。 |
| `XRift4Anim.ENABLED`（本卡新增回退开关） | 本卡新增，卡 5 接线后登记优化表；本卡单测已覆盖设为 `false` 的回退支。 | `ENABLED = false` 时 `available()` 恒返回 `false`，安全回退像素过场。 |

## R1 返修（闭环小o `T746_核查报告.md` P2×2、P3×4）

| 编号 | 改动要点 | 验证结果 |
| --- | --- | --- |
| **P2-1** | `rift4_anim.gd` 调整 P5 幕冠基准框至 `Rect2(614, 26, 400, 400)`（峰值采样仍 `0.547× < 1.00×`、裁进 `P5InnerClip`），右上集中线退远柔化；将幕冠拆为 `P5MuGuanBody`＋右肩支点 `P5MuGuanScythePivot`/`P5MuGuanScytheArm`（零新资源），P5 全程镰臂独立举起 `+4°→-26°`；裂颅 `R2a` 改为左下→右上扑近（`offset (-150,130)→(-58,28)`，`0.86×→1.14×`）逐拍遮挡幕冠。 | 窗口实机逐眼开关像素探针（`xiyou_rift4_anim_fx`）：P5 入场 `7.35s` 幕冠 11/11 眼与镰臂清晰可读（断言 `>= 8` 过），`8.60s`/`9.18s` 裂颅破框渐遮至余 4～5 眼＋举起的镰尖在裂颅右上缘外闪（`p5.progressive_occlusion_by_lielu`、`p5.scythe_arm_raised` 全过；见私密仓 `R1` 目录 `04a_p5_entry_muguan_clear.png`、`04_p5_breakout_muguan_bg.png`）。 |
| **P2-2** | 统一 `SINGULARITY_CENTER := Vector2(702.0, 512.0)` 与 `P10_SINGULARITY := SINGULARITY_CENTER`（P9b 指尖流线、P10 8 块锯齿残页、坍缩环与 96 粒碎屑全部同点 `0.00 px` 零跳位衔接）；新增第 6 页 P9a／P9b 奇点吸弯格框覆层（`Pg6P9aBentFrame`／`Pg6P9bBentFrame`，四边真实向 `(702,512)` 凹弯并遮罩原直边，末 `0.15s` 锁帧移交 P10）。正式 `rift4_mid_end.webp` 1:1 合成仍归卡 5 验收。 | `xiyou_rift4_anim_fx` 实测 `p9b_singularity.distance_to(p10_singularity) < 0.01`，且 `19.45s` P9b 上边中点实弯下凹 `>= 16 px`（`p9b_to_p10.same_singularity_and_bent_frame` 过）；两遍窗口实测直接以 `19.45s` 实绘弯框合成帧作 `rift4_mid_end.webp` 交接 P10 吞页，目检同点连续无跳位（见私密仓 `R1` 目录 `07_p9b_singularity_prepare.png`、`07b_p9b_settle_bent_frame.png`、`08_p10_radial_devour.png`）。 |
| **P3-1** | `rift4_anim.gd` 新增 `P7_FLASH_SEC := 2.0 / 60.0`（60 Hz 精确首 2 帧），`_get_invert_shader()` 新增 `bw_mode` uniform，P7 材质启用 `bw_mode = 1.0` 走纯黑白灰度反色（`1.0 - lum`），紫瞳不再泛绿补色。 | `xiyou_rift4_anim_fx` 按 60 Hz 从 `10.1001s` 连续采样 6 帧，实测 `[1, 1, 0, 0, 0, 0]` 精确 2 帧；窗口实机测闪帧区平均饱和度 `avg_sat < 0.03`（`p7.exact_2frame_flash_and_blank_sfx`、`p7.gpu_flash_is_pure_bw` 全过）。 |
| **P3-2** | `rift4_anim.gd` 将 `_load_audio()` 改为 `_load_optional_audio_safe()`：先纯 GDScript 解析 `.import`/`.remap` 并核验二进制 `RSRC`/`RSCC` 头尾、版本、`AudioStream` 类型与 `packet_sequence` 字节序列，无映射时校验裸 OGG `OggS` 页链与 `\x01vorbis` 识别头；任一损坏直接静音返 `null`，绝不调 `ResourceLoader.load` 刷错。 | `xiyou_rift4_anim_player` 覆盖缺失、坏裸 OGG、坏 `.import` 缓存、截断 `RSRC` 与正常 `rift3_comic_sfx.ogg` 全部通过；独立临时工程映射 `res://content/rift4/rift4_comic_sfx.ogg` 至损坏 `.oggvorbisstr` 实测 `ResourceLoader.exists() == true`、`_load_optional_audio_safe() == null`、Godot 错误数 **`0`**。 |
| **P3-3** | `tests/xiyou_rift4_anim_fx.gd` `_open_map004()` 改为仅记 `rift1/rift2/rift3`（不记 `rift4`，建图期暂关 `XRift.STAGE4` 避开 EV208 自动抢镜后立刻恢复），并断言 `XRift.stage() == 3`、`not XLobbyCorruption.stage4_active()`、`map.lobby_fx.stage3_on()`，确保 P1、P10、P11 实机底图均为真实三阶大厅。**留给卡 5**：端到端三阶大厅起跑→漫画结束与补播→T743 九秒变身联测待卡 5 接线后补齐。 | `xiyou_rift4_anim_fx` `lobby.stage3_backdrop` 通过，R1 截图 `01`、`08`、`09`、`10` 底图均实证为三阶「蚀骨」大厅。 |
| **P3-4** | `tests/xiyou_rift4_anim_player.gd` 将缺全件断言改为 `_asset_exists_override` 隔离夹具（`avail.missing_all_assets_false`、`avail.play_null_without_assets`），另加真实文件一致性校验 `avail.matches_real_assets`（卡 5 加齐 19 图前后均成立）。 | `xiyou_rift4_anim_player` 无头 **109/109** 全过。 |

### R1 复跑实测与关键帧

- **本地专项实测**（Godot 4.7.2，启动前均 `pgrep -x Godot <= 3`，`--audio-driver Dummy`、独立临时 `HOME`、测试模式关）：
  - `xiyou_rift4_anim_player` 无头：**109/109**（0 报错）
  - `xiyou_rift4_anim_fx` 无头：**40/40**；带窗口合成夹具：**45/45**；带窗口定妆实图夹具（含 `19.45s` 弯框尾帧交接两遍）：**57/57**
  - `xiyou_rift3_anim_player` 无头：**83/83**；`xiyou_rift3_anim_fx` 无头：**37/37**；`xiyou_rift3_anim` 无头：**70/70**
  - `xiyou_rimuru_rework` 无头完整 benchmark：**908/908**；`xiyou_input_handled` 无头：**10/10**
  - 独立临时工程损坏 OGG 缓存探针：`ResourceLoader.exists() == true`、`_load_optional_audio_safe() == null`、`ERROR_COUNT == 0`
  - `发行空壳.py check`：102 脚本、1087 函数全过；`语法检查.py`：1372 文件 0 问题；`工具回归.py`：24/24 全过
- **R1 关键帧目录**：`/Users/kyo/Documents/xiyou-design-docs/重制设定/美术定妆图/四阶漫画/卡4_播放器/R1/`（共 12 张，含必交 P4 `03_p4_abyss_muguan_eyes.png`、P5 入场 `04a_p5_entry_muguan_clear.png` 与扑框 `04_p5_breakout_muguan_bg.png`、P9b `07_p9b_singularity_prepare.png` 与末帧弯框 `07b_p9b_settle_bent_frame.png`、P10 `08_p10_radial_devour.png` 及全片其余关键帧，均已目检通过）。

## 本分支提交

- `4fd33e388` T746 四阶利姆露现身漫画卡4：独立 XRift4Anim 播放器、实时特效与专项测试
- `f1bb8fcdf` T746 交付单：逐条实测、云端选测与 10 张关键帧截图登记
- 本次 R1 返修提交（见 `git log`）
