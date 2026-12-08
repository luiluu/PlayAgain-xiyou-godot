class_name XRift4Anim
extends CanvasLayer
## 【小A·未经审查】三阶到四阶利姆露现身漫画动画播放器与实时特效舞台（T746，卡 4；分镜 v0.3＋大厅 v0.5＋D325 文字定稿）。
## - 独立播放器，零改动 rift3_anim.gd；直接复用 comic_halftone.gdshader（运行时调参，不改三阶默认）。
## - 全片 32.5 秒（D325 将 P11 顺延 +1.0s，P1～P10 与 18.5s 预载时刻不变）、7 幕画页、15 格四段状态机：
##   P1 实时入格（0.0–2.6s）→ P2～P9b 动态漫画中段（2.6–19.5s，含 P3 格框蚀融扭曲、P4 程序矢量深渊底＋
##   (160,250,960×220) 限定裂隙窗＋幕冠十一眼逐只点亮、P5 裂颅出格＋幕冠背景层、P7 1.10× 急推上限、
##   P9 4 张递进特写＋金瞳锐芒与暴食黑涡、P9b 18.5s 发 lobby_transform_prepare 预载信号）→
##   P10 实时径向暴食吞页（19.5–21.8s，8 块径向残页向心坍缩露底＋R6 收势前景＋≤96 粒子）→
##   P11 左侧破边微笑残格三连对白与碎页收尾（21.8–32.5s，26px 显式语义断行、25.7s 框边紫蓝微闪不染正文、
##   P11c 南向魔素微尘、P11d ≤20 碎纸粒子，全片粒子 96+20=116 ≤120）。
## - 严格西游档专属（XTianqi.active 守卫，天启篇零泄漏）；19 项 REQUIRED_ASSETS 守卫；OGG 缺失静音续播。

signal finished
signal lobby_transform_prepare

## 回退总开关：false 时 available() 恒为 false
static var ENABLED := true
## 跳过后待事件层补播的句键列表（按 LINE_ORDER 顺序）；每次开播前清空，自然播满 32.5s 为空
static var missed_lines: Array[String] = []
## 专项测试专用：覆盖资源存在性判定与贴图加载（默认空 Callable，走 ResourceLoader）
static var _asset_exists_override: Callable = Callable()
static var _asset_load_override: Callable = Callable()

const LAYER := 88                  # 盖过地图黑幕（80），位于 XMoviePlayer（89）／XToast（90）下方
const NODE_NAME := "XRift4Anim"
const STAGE_SIZE := Vector2(1280, 720)

## D325 定稿总时长 32.5s（P1～P10 与 18.5s 预载时刻不变，P11 顺延 +1.0s）
const TOTAL_DURATION := 32.5
const PHASE_P1_END := 2.6
const PREPARE_TIME := 18.5         # v0.5 第 4.4 节：P9b 全屏遮挡期内仅发一次 lobby_transform_prepare 预载信号
const PHASE_MID_END := 19.5        # P2～P9b 共 16.9s
const PHASE_P10_END := 21.8        # P10 实时径向吞页 2.3s（19.5–21.8s）
const P11B_START := 24.3
const P11B_FLASH_TIME := 25.7      # P11b 残格破边与气泡角单拍紫蓝微闪中心时刻
const P11C_START := 27.3
const PHASE_P11D_START := 30.9     # D325：P11d 碎纸收尾起始（30.9–32.5s）
const SKIP_GUARD_SEC := 0.8
const SKIP_FADE_SEC := 0.25
const END_FADE_SEC := 0.3
const FIRST_FRAME_SPIKE_SEC := 0.105
const FIRST_FRAME_CLAMP_SEC := 1.0 / 30.0

## 实时特效几何常量与硬上限
const SHADER_HALFTONE := "res://modes/xiyou/ui/shaders/comic_halftone.gdshader"
const P1_TARGET_RECT := Rect2(48, 56, 560, 440)
const P1_SHRINK_SEC := 0.30
const P4_RIFT_WINDOW_RECT := Rect2(160, 250, 960, 220)   # P4 限定裂隙窗（严禁将 1024×256 拉伸铺满全屏）
const P4_MUGUAN_STAGE_RECT := Rect2(340, 195, 600, 600)  # P4 幕冠基准框（峰值 600/768×1.08 = 0.844×）
const P4_MUGUAN_ZOOM_MAX := 1.08
const P4_EYE_LIGHT_START := 6.2
const P4_EYE_LIGHT_END := 6.8
const P5_FRAME_RECT := Rect2(260, 72, 760, 576)
const P5_MUGUAN_STAGE_RECT := Rect2(614, 26, 400, 400)   # P5 幕冠背景基准框（峰值 400/768×1.05 = 0.547×；上沿空边裁出格顶使 11 眼与镰臂落于右上清晰区）
const P5_MUGUAN_ZOOM_MAX := 1.05
const P5_MUGUAN_SCYTHE_PIVOT_768 := Vector2(398.0, 244.0) # 幕冠右肩关节在 768² 贴图空间坐标
const P5_MUGUAN_SCYTHE_START_DEG := 4.0
const P5_MUGUAN_SCYTHE_END_DEG := -26.0
const P7_EYE_REGION_1024 := Rect2(256, 224, 512, 114)    # 裂颅七横眼裁切带（硬保 ≥480×108）
const P7_ZOOM_MAX := 1.10                                # P7 急推硬上限（锁定 1.10×，不套三阶 1.12×）
const P7_FLASH_SEC := 2.0 / 60.0                         # P7 首 2 帧黑白反色闪（按 60 Hz 精确 2 帧）
const P9_START := 14.5
const P9_DURATION := 2.5
const SINGULARITY_CENTER := Vector2(702.0, 512.0)        # P9b 指尖奇点与 P10 径向吞页同点中心（零跳位衔接）
const P10_SINGULARITY := SINGULARITY_CENTER
const P10_SHARD_WEDGE_COUNT := 8
const P10_SHARD_AMOUNT := 96
const P11_SHARD_AMOUNT := 20
const MAX_TOTAL_SHARDS := 120                            # 全片粒子总预算 96 + 20 = 116 <= 120

## P5 幕冠（R2-02）右镰式骨臂与主体分片轮廓（768² 贴图空间，供镰臂独立举起动画，零新资源）
const MUGUAN_SCYTHE_POLY_768: Array[Vector2] = [
	Vector2(396.0, 225.0),
	Vector2(570.0, 217.0),
	Vector2(714.0, 195.0),
	Vector2(722.0, 278.0),
	Vector2(676.0, 345.0),
	Vector2(624.0, 420.0),
	Vector2(562.0, 466.0),
	Vector2(444.0, 534.0),
	Vector2(342.0, 582.0),
	Vector2(338.0, 550.0),
	Vector2(450.0, 458.0),
	Vector2(544.0, 360.0),
	Vector2(566.0, 270.0),
	Vector2(396.0, 266.0),
]
const MUGUAN_BODY_POLY_768: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(768.0, 0.0),
	Vector2(768.0, 192.0),
	Vector2(570.0, 218.0),
	Vector2(398.0, 228.0),
	Vector2(398.0, 264.0),
	Vector2(564.0, 270.0),
	Vector2(542.0, 360.0),
	Vector2(448.0, 458.0),
	Vector2(336.0, 550.0),
	Vector2(342.0, 584.0),
	Vector2(446.0, 536.0),
	Vector2(564.0, 468.0),
	Vector2(626.0, 422.0),
	Vector2(678.0, 346.0),
	Vector2(724.0, 278.0),
	Vector2(768.0, 278.0),
	Vector2(768.0, 768.0),
	Vector2(0.0, 768.0),
]

## 幕冠（R2-02）十一只群眼在 768×768 贴图坐标中的精确眼框（按 T726_R2_眼带标注.json 经 x_map/y_map 映射 ×0.75，按左→右排序）
const MUGUAN_EYE_RECTS_768: Array[Rect2] = [
	Rect2(195.75, 224.25, 22.5, 14.25),
	Rect2(196.50, 205.50, 24.0, 11.25),
	Rect2(218.25, 240.75, 27.0, 9.75),
	Rect2(235.50, 174.75, 37.5, 16.50),
	Rect2(252.75, 222.00, 51.0, 9.75),
	Rect2(264.75, 191.25, 54.75, 14.25),
	Rect2(318.00, 204.00, 57.0, 15.00),
	Rect2(326.25, 171.75, 48.75, 11.25),
	Rect2(399.00, 176.25, 64.5, 15.00),
	Rect2(441.75, 195.75, 40.5, 9.00),
	Rect2(524.25, 174.00, 48.0, 9.75),
]

## 全套 19 项核心定稿素材路径（分镜 v0.3 第 3.3 节 #1～#19，落盘于 content/rift4/，由卡 5 交付）
const ASSET_DIR := "res://content/rift4/"
const TEX_R1_1 := "res://content/rift4/rift4_r1_1.webp"
const TEX_R1_2 := "res://content/rift4/rift4_r1_2.webp"
const TEX_R1_3 := "res://content/rift4/rift4_r1_3.webp"
const TEX_R1_4 := "res://content/rift4/rift4_r1_4.webp"
const TEX_R2_MOB := "res://content/rift4/rift4_r2_mob.webp"
const TEX_R3_FLAME := "res://content/rift4/rift4_r3_flame.webp"
const TEX_R4_CAGE := "res://content/rift4/rift4_r4_cage.webp"
const TEX_R7_P8A := "res://content/rift4/rift4_r7_p8a.webp"
const TEX_R8_P8B := "res://content/rift4/rift4_r8_p8b.webp"
const TEX_R5A_P9 := "res://content/rift4/rift4_r5a_p9.webp"
const TEX_R5B_1 := "res://content/rift4/rift4_r5b_1.webp"
const TEX_R5B_2 := "res://content/rift4/rift4_r5b_2.webp"
const TEX_R5B_3 := "res://content/rift4/rift4_r5b_3.webp"
const TEX_R9_P9A := "res://content/rift4/rift4_r9_p9a.webp"
const TEX_R10_P9B := "res://content/rift4/rift4_r10_p9b.webp"
const TEX_MID_END := "res://content/rift4/rift4_mid_end.webp"
const TEX_R6_SETTLE := "res://content/rift4/rift4_r6_settle.webp"
const TEX_R5C_PORTRAIT := "res://content/rift4/rift4_r5c_portrait.webp"
const TEX_R2B_LURK := "res://content/rift4/rift4_r2b_lurk.webp"
const AUDIO_SFX := "res://content/rift4/rift4_comic_sfx.ogg"   # 可选同步音效轨（不入 REQUIRED_ASSETS，缺失静音续播）
const VIDEO_MID := "res://content/rift4/rift4_comic_mid.ogv"   # 可选外部整段视频覆盖口

## 精确 19 项必备视觉素材（#1～#19 编号与分镜 v0.3 第 3.3 节逐字对齐，含 #16 尾帧、#18 微笑像、#19 幕冠深渊层）
const REQUIRED_ASSETS: Array[String] = [
	TEX_R1_1,          # #1
	TEX_R1_2,          # #2
	TEX_R1_3,          # #3
	TEX_R1_4,          # #4
	TEX_R2_MOB,        # #5
	TEX_R3_FLAME,      # #6
	TEX_R4_CAGE,       # #7
	TEX_R7_P8A,        # #8
	TEX_R8_P8B,        # #9
	TEX_R5A_P9,        # #10
	TEX_R5B_1,         # #11
	TEX_R5B_2,         # #12
	TEX_R5B_3,         # #13
	TEX_R9_P9A,        # #14
	TEX_R10_P9B,       # #15
	TEX_MID_END,       # #16
	TEX_R6_SETTLE,     # #17
	TEX_R5C_PORTRAIT,  # #18
	TEX_R2B_LURK,      # #19
]

## D314 A1 色板：黑白网点＋暗紫黑＋冰蓝魔素＋仅 P9 点亮一抹金瞳（严禁橙黄火／朱红杂色）
const COLOR_INK := Color("0b0b0e")
const COLOR_PAPER := Color("f4f2ec")
const COLOR_GRAY_DARK := Color("6e6e75")
const COLOR_GRAY_LIGHT := Color("b8b8be")
const COLOR_AFTER_TEXT := Color("dcdce0")
const COLOR_ABYSS_DARK := Color("1a0d2e")
const COLOR_ABYSS_PURPLE := Color("5a2d9c")
const COLOR_PURPLE_BRIGHT := Color("a87bff")
const COLOR_ICE_BLUE := Color("4cc9f0")
const COLOR_ICE_GLOW := Color("b8ecff")
const COLOR_GOLD_EYE := Color("f2c94c")       # A1 硬限定：仅用于 P9 面部特写金瞳锐芒

enum Phase {
	P1 = 0,
	MID = 1,
	P10 = 2,
	P11 = 3,
}

const PHASE_NAMES := {
	Phase.P1: "P1",
	Phase.MID: "MID",
	Phase.P10: "P10",
	Phase.P11: "P11",
}

## 5 句审定台词时间轴与已看全阈值（正文直读 XRift.rift4_line，零重复写死；D325 P11 顺延 +1.0s 至 32.5s）
const LINE_ORDER: Array[String] = ["whisper", "sense", "devour", "stay", "after"]
const DIALOGUE_CUES: Array[Dictionary] = [
	{"key": "whisper", "start": 0.4,  "end": 2.4,  "seen_at": 2.2,  "style": "narration_p1",  "show_speaker": false},
	{"key": "sense",   "start": 21.9, "end": 24.2, "seen_at": 23.9, "style": "speech_bubble", "show_speaker": true},
	{"key": "devour",  "start": 24.4, "end": 27.2, "seen_at": 26.9, "style": "speech_bubble", "show_speaker": true},
	{"key": "stay",    "start": 27.4, "end": 30.8, "seen_at": 30.5, "style": "speech_bubble", "show_speaker": true},
	{"key": "after",   "start": 31.0, "end": 32.4, "seen_at": 32.2, "style": "narration_end", "show_speaker": false},
]

## D325 定稿 12 处实时叠字（11 拟声＋1 全片唯一意境字「吞」，P7 留白无字；跨格零重字）
const SFX_CUES: Array[Dictionary] = [
	{"id": "p2_hum",      "panel": "P2",  "kind": "sfx",    "text": "嗡——",   "start": 2.8,   "end": 4.2,   "pos": Vector2(930, 114),  "size": 46, "color": COLOR_INK,   "outline": COLOR_ABYSS_PURPLE, "rot_deg": -6.0},
	{"id": "p3_sizzle",   "panel": "P3",  "kind": "sfx",    "text": "滋啦！", "start": 4.4,   "end": 5.9,   "pos": Vector2(855, 518),  "size": 52, "color": COLOR_PAPER, "outline": COLOR_ABYSS_PURPLE, "rot_deg": 6.0,   "ice_shadow": true},
	{"id": "p4_shatter",  "panel": "P4",  "kind": "sfx",    "text": "崩！",   "start": 6.1,   "end": 7.2,   "pos": Vector2(182, 168),  "size": 52, "color": COLOR_PAPER, "outline": COLOR_ABYSS_DARK,   "rot_deg": -9.0},
	{"id": "p5_roar",     "panel": "P5",  "kind": "sfx",    "text": "吼——！", "start": 7.4,   "end": 9.1,   "pos": Vector2(818, 474),  "size": 64, "color": COLOR_INK,   "outline": COLOR_PAPER,        "rot_deg": -8.0,  "purple_shadow": true},
	{"id": "p6_whoosh",   "panel": "P6",  "kind": "sfx",    "text": "唰！",   "start": 9.25,  "end": 10.05, "pos": Vector2(952, 86),   "size": 52, "color": COLOR_PAPER, "outline": COLOR_ICE_BLUE,     "rot_deg": -14.0, "sharp": true},
	{"id": "p8_blaze",    "panel": "P8",  "kind": "sfx",    "text": "呼——！", "start": 11.0,  "end": 12.0,  "pos": Vector2(150, 444),  "size": 54, "color": COLOR_INK,   "outline": COLOR_ICE_BLUE,     "rot_deg": -8.0},
	{"id": "p8a_corrode", "panel": "P8a", "kind": "sfx",    "text": "嗤！",   "start": 12.2,  "end": 13.2,  "pos": Vector2(364, 246),  "size": 52, "color": COLOR_PAPER, "outline": COLOR_ICE_BLUE,     "rot_deg": -10.0, "sharp": true},
	{"id": "p8b_crunch",  "panel": "P8b", "kind": "sfx",    "text": "嘎吱！", "start": 13.4,  "end": 14.4,  "pos": Vector2(786, 540),  "size": 54, "color": COLOR_PAPER, "outline": COLOR_ABYSS_PURPLE, "rot_deg": -11.0, "ice_shadow": true},
	{"id": "p9_rumble",   "panel": "P9",  "kind": "sfx",    "text": "隆隆——！", "start": 14.7, "end": 16.65, "pos": Vector2(822, 122),  "size": 58, "color": COLOR_PAPER, "outline": COLOR_INK,          "rot_deg": -5.0,  "ice_shadow": true},
	{"id": "p9a_boom",    "panel": "P9a", "kind": "sfx",    "text": "轰——！", "start": 17.1,  "end": 18.15, "pos": Vector2(286, 266),  "size": 66, "color": COLOR_PAPER, "outline": COLOR_INK,          "rot_deg": -10.0, "ice_shadow": true},
	{"id": "p9b_zip",     "panel": "P9b", "kind": "sfx",    "text": "咻！",   "start": 18.3,  "end": 19.4,  "pos": Vector2(1018, 356), "size": 52, "color": COLOR_PAPER, "outline": COLOR_ICE_BLUE,     "rot_deg": -12.0, "sharp": true},
	{"id": "p10_devour",  "panel": "P10", "kind": "devour", "text": "吞",     "start": 19.5,  "end": 20.0,  "pos": Vector2(560, 224),  "size": 92, "color": COLOR_PAPER, "outline": COLOR_INK,          "rot_deg": -14.0},
]

## P2～P9b 中段 12 格时间窗与主矩形（严格对齐分镜 v0.3 第 2.2/2.3 节）
const MID_PANELS: Array[Dictionary] = [
	{"panel": "P2",  "start": 2.6,  "end": 4.3,  "rect": Rect2(632, 56, 600, 440),  "accent": COLOR_ABYSS_PURPLE},
	{"panel": "P3",  "start": 4.3,  "end": 6.0,  "rect": Rect2(48, 512, 1184, 168), "accent": COLOR_PURPLE_BRIGHT},
	{"panel": "P4",  "start": 6.0,  "end": 7.3,  "rect": P4_RIFT_WINDOW_RECT,       "accent": COLOR_ABYSS_DARK},
	{"panel": "P5",  "start": 7.3,  "end": 9.2,  "rect": P5_FRAME_RECT,             "accent": COLOR_ABYSS_PURPLE},
	{"panel": "P6",  "start": 9.2,  "end": 10.1, "rect": Rect2(340, 36, 880, 220),  "accent": COLOR_ICE_BLUE},
	{"panel": "P7",  "start": 10.1, "end": 10.9, "rect": Rect2(370, 276, 540, 120), "accent": COLOR_PURPLE_BRIGHT},
	{"panel": "P8",  "start": 10.9, "end": 12.1, "rect": Rect2(96, 412, 860, 276),  "accent": COLOR_ICE_BLUE},
	{"panel": "P8a", "start": 12.1, "end": 13.3, "rect": Rect2(48, 44, 780, 340),   "accent": COLOR_ICE_BLUE},
	{"panel": "P8b", "start": 13.3, "end": 14.5, "rect": Rect2(440, 344, 792, 340), "accent": COLOR_PURPLE_BRIGHT},
	{"panel": "P9",  "start": 14.5, "end": 17.0, "rect": Rect2(60, 94, 1160, 532),  "accent": COLOR_GOLD_EYE},
	{"panel": "P9a", "start": 17.0, "end": 18.2, "rect": Rect2(48, 40, 760, 348),   "accent": COLOR_ICE_BLUE},
	{"panel": "P9b", "start": 18.2, "end": 19.5, "rect": Rect2(340, 326, 892, 358), "accent": COLOR_ICE_BLUE},
]

## P11 左侧破边残格轮廓（相对 480×440 容器：右下刻意保宽至 x≈458 完整露出 R5c 右下角唯一冰蓝史莱姆彩蛋，仍离右侧气泡 ≥44px）
const P11_SHARD_INNER: Array[Vector2] = [
	Vector2(14, 14),
	Vector2(456, 12),
	Vector2(442, 128),
	Vector2(462, 160),
	Vector2(448, 286),
	Vector2(466, 326),
	Vector2(454, 424),
	Vector2(16, 422),
]
const P11_SHARD_OUTER: Array[Vector2] = [
	Vector2(7, 7),
	Vector2(465, 5),
	Vector2(450, 126),
	Vector2(471, 160),
	Vector2(456, 284),
	Vector2(475, 327),
	Vector2(461, 432),
	Vector2(9, 430),
]

static var _re_speaker: RegEx = null
static var _re_mv_code: RegEx = null
static var _invert_shader: Shader = null
static var _cached_shard_tex: Texture2D = null
static var _cached_feather_tex: Texture2D = null
static var _cached_glint_glow_tex: Texture2D = null
static var _cached_p1_fallback_tex: Texture2D = null
static var _cached_mid_end_fallback_tex: Texture2D = null
static var _cached_r6_fallback_tex: Texture2D = null
static var _cached_r5c_fallback_tex: Texture2D = null

var _viewport_tex: Texture2D = null
var _placeholder_mode := false
var _mid_assets_ready := false
var _t := 0.0
var _phase := Phase.P1
var _skipping := false
var _skipped := false
var _skip_time := -1.0
var _fade := 0.0
var _done := false
var _pressed := false
var _first_frame := true
var _mid_started := false
var _prepare_emitted := false
var _prepare_emit_count := 0
var _active_dialogue_key := ""
var _active_dialogue_text := ""
var _active_dialogue_speaker := ""
var _active_panel := "P1"

var _p1_mix_amount := 0.0
var _p1_zoom := 1.0
var _p4_muguan_lit_eyes := 0
var _p4_rift_zoom := 1.0
var _p4_muguan_zoom := 1.0
var _p5_muguan_zoom := 1.0
var _p5_muguan_scythe_deg := P5_MUGUAN_SCYTHE_START_DEG
var _p5_muguan_scythe_base_pos := Vector2.ZERO
var _p7_zoom := 1.0
var _p9_step_index := 0
var _p9b_frame_bend := 0.0
var _p10_collapse_u := 0.0
var _p10_shards_fired := false
var _p11_shards_fired := false
var _p11_last_bubble_key := ""

# 实例级定稿贴图缓存（随播放器释放，不常驻污染启动内存）
var _tex_r1: Array[Texture2D] = []
var _tex_r2_mob: Texture2D = null
var _tex_r2b_lurk: Texture2D = null
var _tex_r3_flame: Texture2D = null
var _tex_r4_cage: Texture2D = null
var _tex_r7_p8a: Texture2D = null
var _tex_r8_p8b: Texture2D = null
var _tex_r5_seq: Array[Texture2D] = []   # [R5a, R5b-1, R5b-2, R5b-3]
var _tex_r9_p9a: Texture2D = null
var _tex_r10_p9b: Texture2D = null
var _p7_eye_atlas: AtlasTexture = null

var _root: Control
var _stage_layer: Control

# P1 实时入格层
var _p1_layer: Control
var _p1_gutter: ColorRect
var _p1_frame: Panel
var _p1_tex_rect: TextureRect
var _p1_mat: ShaderMaterial
var _p1_ice_shimmer: Polygon2D

# MID 动态漫画中段层（6 页完整舞台）
var _mid_layer: Control
var _video_player: VideoStreamPlayer
var _mid_placeholder_box: Panel
var _mid_placeholder_label: Label
var _mid_stage: Control
# 第 1 页（P1 左格留驻 + P2 漩涡 + P3 通栏 + 格框蚀融扭曲浆脉）
var _page1: Control
var _pg1_left_frame: Panel
var _pg1_left_tex: TextureRect
var _pg1_p2_frame: Panel
var _pg1_p2_img_a: TextureRect
var _pg1_p2_img_b: TextureRect
var _pg1_p3_frame: Panel
var _pg1_p3_img_a: TextureRect
var _pg1_p3_img_b: TextureRect
var _pg1_melt_layer: Control
var _pg1_melt_lines: Array[Line2D] = []
var _pg1_melt_base_pts: Array[PackedVector2Array] = []
var _pg1_melt_blobs: Array[Polygon2D] = []
# 第 2 页（P4 程序矢量深渊底 + 限定裂隙窗 + 幕冠 11 眼逐亮 + 3 块碎格 + P5 幕冠背景 + 裂颅出格）
var _page2: Control
var _pg2_p4_root: Control
var _pg2_p4_abyss_bg: Control
var _pg2_p4_morph_shadow: Polygon2D
var _pg2_p4_rift_window: Control
var _pg2_p4_rift_tex: TextureRect
var _pg2_p4_muguan_wrap: Control
var _pg2_p4_muguan_body: TextureRect
var _pg2_p4_muguan_eyes: Array[TextureRect] = []
var _pg2_p4_rift_feather: TextureRect
var _pg2_p4_shards: Array[Node2D] = []
var _pg2_p5_root: Control
var _pg2_p5_frame: Panel
var _pg2_p5_inner: Control
var _pg2_p5_muguan_wrap: Control
var _pg2_p5_muguan_body: Polygon2D
var _pg2_p5_muguan_scythe_pivot: Node2D
var _pg2_p5_muguan_scythe_poly: Polygon2D
var _pg2_p5_muguan_eyes: Array[TextureRect] = []
var _pg2_p5_rays: Control
var _pg2_p5_mob: TextureRect
# 第 3 页（P6 黑炎降临 + P7 裂颅七横眼反打 + P8 黑炎狱落地对峙）
var _page3: Control
var _pg3_p6_frame: Panel
var _pg3_p6_img: TextureRect
var _pg3_p6_flame_out: Polygon2D
var _pg3_p6_flame_core: Polygon2D
var _pg3_p6_speed: Control
var _pg3_p7_frame: Panel
var _pg3_p7_img: TextureRect
var _pg3_p7_mat: ShaderMaterial
var _pg3_p8_frame: Panel
var _pg3_p8_img: TextureRect
var _pg3_p8_flame_rim: Line2D
# 第 4 页（P8a 捕食初现 + P8b 捕食噬臂）
var _page4: Control
var _pg4_p8a_frame: Panel
var _pg4_p8a_img: TextureRect
var _pg4_p8b_gutter: ColorRect
var _pg4_p8b_frame: Panel
var _pg4_p8b_img: TextureRect
var _pg4_p8b_suction: Control
# 第 5 页（P9 暴食之王特写：4 张递进静图 + 实时暴食黑蓝旋涡 + 唯一金瞳锐芒）
var _page5: Control
var _pg5_p9_frame: Panel
var _pg5_p9_img_a: TextureRect
var _pg5_p9_img_b: TextureRect
var _pg5_vortex_root: Control
var _pg5_vortex_rings: Array[Polygon2D] = []
var _pg5_gold_root: Control
var _pg5_gold_glow: TextureRect
var _pg5_gold_star: Polygon2D
# 第 6 页（P9a 暴食双怪吞噬 + P9b 奇点收束吸框，18.5s 发预载信号，末 0.15s 定格对齐 rift4_mid_end.webp）
var _page6: Control
var _pg6_p9a_frame: Panel
var _pg6_p9a_img: TextureRect
var _pg6_p9a_mat: ShaderMaterial
var _pg6_p9a_flow: Control
var _pg6_p9a_warp: Node2D
var _pg6_p9a_warp_masks: Array[Polygon2D] = []
var _pg6_p9a_warp_glow: Line2D
var _pg6_p9a_warp_border: Line2D
var _pg6_p9b_gutter: ColorRect
var _pg6_p9b_frame: Panel
var _pg6_p9b_img: TextureRect
var _pg6_p9b_warp: Node2D
var _pg6_p9b_warp_masks: Array[Polygon2D] = []
var _pg6_p9b_warp_glow: Line2D
var _pg6_p9b_warp_border: Line2D
var _pg6_p9b_pull: Control

# P10 实时径向暴食吞页层（严禁全屏不透明底板，确保实时露底）
var _p10_layer: Control
var _p10_end_rect: TextureRect
var _p10_wedges_root: Control
var _p10_wedges: Array[Node2D] = []
var _p10_wedge_polys: Array[Polygon2D] = []
var _p10_wedge_dirs: Array[Vector2] = []
var _p10_wedge_spins: Array[float] = []
var _p10_wedge_delays: Array[float] = []
var _p10_wedge_mat: ShaderMaterial
var _p10_vortex_root: Control
var _p10_vortex_outer: Polygon2D
var _p10_vortex_mid: Polygon2D
var _p10_vortex_core: Polygon2D
var _p10_shards: CPUParticles2D
var _p10_settle_rect: TextureRect

# P11 破框残格三连对白与碎页收尾层
var _p11_layer: Control
var _p11_dim: ColorRect
var _p11_portrait_box: Panel
var _p11_portrait_rect: TextureRect
var _p11_portrait_poly: Polygon2D
var _p11_border_line: Line2D
var _p11_flash_edge: Line2D
var _p11_south_motes: Array[Polygon2D] = []
var _p11_shards: CPUParticles2D

# 叠字层（11 拟声＋1 唯一意境字「吞」）
var _sfx_layer: Control
var _sfx_labels := {}

# 对白气泡／旁白框层
var _dialogue_layer: Control
var _narration_p1_box: PanelContainer
var _narration_p1_label: Label
var _speech_group: Control
var _speech_nameplate: PanelContainer
var _speech_speaker_label: Label
var _speech_bubble_wrap: Control
var _speech_tail_white: Polygon2D
var _speech_tail_outline: Line2D
var _speech_bubble_box: PanelContainer
var _speech_flash_corner: Line2D
var _speech_text_label: Label
var _narration_end_box: PanelContainer
var _narration_end_label: Label

var _fade_rect: ColorRect
var _sfx_player: AudioStreamPlayer


## 全片粒子总预算（P10 96 ＋ P11d 20 = 116 <= 120）
static func total_shard_budget() -> int:
	return P10_SHARD_AMOUNT + P11_SHARD_AMOUNT


## 西游档专属守卫（XTianqi.active 为真时严格拦截，天启篇零泄漏）
static func _xiyou_only_guard() -> bool:
	var s := XState.current
	if s != null and XTianqi.active(s):
		return false
	return true


## 资源存在性检查（测试可注入 _asset_exists_override，不碰真实文件）
static func _asset_exists(path: String) -> bool:
	if _asset_exists_override.is_valid():
		return bool(_asset_exists_override.call(path))
	return ResourceLoader.exists(path)


## 开关守卫：仅西游档且 STAGE2/STAGE3/STAGE4/RIFT4_ANIM 全开才为真
static func _rift_switch_on() -> bool:
	if not _xiyou_only_guard():
		return false
	if not XRift.STAGE2:
		return false
	if not XRift.STAGE3:
		return false
	if not XRift.STAGE4:
		return false
	if not XRift.RIFT4_ANIM:
		return false
	return true


## 开关全开、非天启篇且全部 19 项核心定稿视觉素材就绪才返回 true；OGG 不在此列，缺 OGG 静音续播不回退
static func available() -> bool:
	if not ENABLED or not _rift_switch_on():
		return false
	for p in REQUIRED_ASSETS:
		if not _asset_exists(p):
			return false
	return true


## 按跳过时刻（秒）计算未看全的句键（严格按 LINE_ORDER 顺序）
static func compute_missed_lines(at_time: float) -> Array[String]:
	var out: Array[String] = []
	for cue in DIALOGUE_CUES:
		if at_time < float(cue.seen_at):
			out.append(str(cue.key))
	return out


## 直读 XRift.rift4_line(key) 并剥离 MV 控制符与前导换行空白，返回 {"speaker": 名签, "text": 纯正文}
static func parse_rift_line(key: String) -> Dictionary:
	var raw := XRift.rift4_line(key)
	if raw == "":
		return {"speaker": "", "text": ""}
	if _re_speaker == null:
		_re_speaker = RegEx.create_from_string("\\\\n<([^>]*)>")
	if _re_mv_code == null:
		_re_mv_code = RegEx.create_from_string("(?i)\\\\(?:[ci]\\[\\d+\\]|[|!.{}<>^$])")
	var speaker := ""
	var s := raw
	var m := _re_speaker.search(s)
	if m != null:
		speaker = m.get_string(1)
		s = s.substr(0, m.get_start()) + s.substr(m.get_end())
	s = _re_mv_code.sub(s, "", true).strip_edges()
	return {"speaker": speaker, "text": s}


## D325 显式语义断行（仅在标点边界插入 \n，绝不硬编码正文，零改动任何字词）：
## - sense：省略号后断成 2 行（18＋11 字）
## - devour：句号后断成 2 行（17＋20 字）
## - stay：句号后与下句首逗号后断成 3 行（23＋10＋13 字），「兑换大厅落脚」独立成行、零劈词
static func format_bubble_text(key: String, clean_text: String) -> String:
	if clean_text.contains("\n"):
		return clean_text
	if key == "sense":
		var idx := clean_text.find("……")
		if idx >= 0 and idx + 2 < clean_text.length():
			return clean_text.substr(0, idx + 2) + "\n" + clean_text.substr(idx + 2)
	elif key == "devour":
		var idx := clean_text.find("。")
		if idx >= 0 and idx + 1 < clean_text.length():
			return clean_text.substr(0, idx + 1) + "\n" + clean_text.substr(idx + 1)
	elif key == "stay":
		var idx1 := clean_text.find("。")
		if idx1 >= 0 and idx1 + 1 < clean_text.length():
			var head := clean_text.substr(0, idx1 + 1)
			var tail := clean_text.substr(idx1 + 1)
			var idx2 := tail.find("，")
			if idx2 >= 0 and idx2 + 1 < tail.length():
				return head + "\n" + tail.substr(0, idx2 + 1) + "\n" + tail.substr(idx2 + 1)
			return head + "\n" + tail
	return clean_text


## 时间码对应的四段状态枚举
static func phase_at(at_time: float) -> int:
	if at_time < PHASE_P1_END:
		return Phase.P1
	if at_time < PHASE_MID_END:
		return Phase.MID
	if at_time < PHASE_P10_END:
		return Phase.P10
	return Phase.P11


static func phase_name(p: int) -> String:
	return str(PHASE_NAMES.get(p, "P1"))


## 启动播放器：天启篇无条件返回 null；正常模式校验 available()，allow_placeholder=true 允许测试占位跑通
static func play(parent: Node, viewport_tex: Texture2D = null, allow_placeholder := false) -> XRift4Anim:
	if not _xiyou_only_guard():
		return null
	var ready_assets := available()
	if not ready_assets and not allow_placeholder:
		return null
	missed_lines.clear()
	var anim := XRift4Anim.new()
	anim.name = NODE_NAME
	anim._viewport_tex = viewport_tex
	anim._placeholder_mode = not ready_assets
	if parent != null:
		parent.add_child(anim)
	return anim


func _init() -> void:
	layer = LAYER
	_build_tree()


func _ready() -> void:
	var p1_tex: Texture2D = _viewport_tex if _viewport_tex != null else _get_p1_fallback_tex()
	if _p1_tex_rect != null:
		_p1_tex_rect.texture = p1_tex
	if _pg1_left_tex != null:
		_pg1_left_tex.texture = p1_tex
	_bind_p4_shard_textures(p1_tex)
	_speech_speaker_label.text = str(parse_rift_line("sense").speaker)
	_load_assets()
	_sync_p10_textures()
	_sync_p11_portrait_texture(1.0)
	_sync_visuals()


func _gui_input(e: InputEvent) -> void:
	if _done:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if not _skipping and _t >= SKIP_GUARD_SEC:
			_pressed = true
	XKeyMap.handled(self)


## 播放期间吃掉下层输入；0.8s 保护期内忽略跳过，0.8s 后任意按键／点击／触屏／手柄单次跳过；零设备提示字
func _input(e: InputEvent) -> void:
	if _done:
		return
	var is_skip_press: bool = e.is_action_pressed("ui_accept") \
		or e.is_action_pressed("ui_cancel") \
		or (e is InputEventKey and e.pressed and not e.echo) \
		or (e is InputEventJoypadButton and e.pressed) \
		or (e is InputEventScreenTouch and e.pressed) \
		or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
	if is_skip_press and not _skipping and _t >= SKIP_GUARD_SEC:
		_pressed = true
	if e is InputEventKey or e is InputEventJoypadButton or e is InputEventScreenTouch or e is InputEventMouseButton:
		XKeyMap.handled(self)


func _process(delta: float) -> void:
	if _done:
		return
	var scale := maxf(Engine.time_scale, 0.001)
	if _video_player != null:
		_video_player.speed_scale = 1.0 / scale
	var real_dt := delta / scale
	if _first_frame:
		_first_frame = false
		if real_dt > FIRST_FRAME_SPIKE_SEC:
			real_dt = minf(real_dt, FIRST_FRAME_CLAMP_SEC)
	step(real_dt, _pressed)
	_pressed = false


## 推进 dt 真实秒；skip_pressed=true 表示本帧有跳过按键／点击
func step(dt: float, skip_pressed := false) -> void:
	if _done:
		return
	var real_dt := maxf(dt, 0.0)
	if _skipping:
		_advance_skip_fade(real_dt)
		return
	_t += real_dt
	if _t >= TOTAL_DURATION:
		_t = TOTAL_DURATION
		_emit_transform_prepare()
		_sync_visuals()
		_finish()
		return
	if skip_pressed and _t >= SKIP_GUARD_SEC:
		_begin_skip()
		return
	_sync_visuals()


func _emit_transform_prepare() -> void:
	if _prepare_emitted:
		return
	_prepare_emitted = true
	_prepare_emit_count += 1
	lobby_transform_prepare.emit()


func _begin_skip() -> void:
	if _skipping or _done:
		return
	_skipping = true
	_skipped = true
	_skip_time = _t
	missed_lines = compute_missed_lines(_skip_time)
	_fade = 0.0
	if _fade_rect != null:
		_fade_rect.color.a = 0.0


func _advance_skip_fade(dt: float) -> void:
	_fade = minf(1.0, _fade + dt / SKIP_FADE_SEC)
	if _fade_rect != null:
		_fade_rect.color.a = _fade
	if _fade >= 1.0:
		# 早跳防漏闸：黑幕全不透明撤罩前若尚未发过预载信号，必补发一次
		_emit_transform_prepare()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if _video_player != null:
		_video_player.stop()
	if _sfx_player != null:
		_sfx_player.stop()
	if _p10_shards != null:
		_p10_shards.emitting = false
	if _p11_shards != null:
		_p11_shards.emitting = false
	finished.emit()
	queue_free()


## 供测试与调试读取内部状态
func state() -> Dictionary:
	var active_sfx: Array[String] = []
	for cue in SFX_CUES:
		var cid := str(cue.id)
		var lbl: Label = _sfx_labels.get(cid)
		if lbl != null and lbl.visible:
			active_sfx.append(cid)
	var p10_wedges_vis := 0
	for w in _p10_wedges:
		if w.visible:
			p10_wedges_vis += 1
	return {
		"layer": layer,
		"t": _t,
		"phase": _phase,
		"phase_name": phase_name(_phase),
		"active_panel": _active_panel,
		"active_dialogue_key": _active_dialogue_key,
		"active_dialogue_text": _active_dialogue_text,
		"active_dialogue_speaker": _active_dialogue_speaker,
		"nameplate_visible": _speech_group.visible and _speech_nameplate.visible,
		"active_sfx_ids": active_sfx,
		"skipping": _skipping,
		"skipped": _skipped,
		"skip_time": _skip_time,
		"fade": _fade,
		"done": _done,
		"placeholder_mode": _placeholder_mode,
		"mid_assets_ready": _mid_assets_ready,
		"audio_loaded": _sfx_player != null,
		"prepare_emitted": _prepare_emitted,
		"prepare_emit_count": _prepare_emit_count,
		"missed_lines": missed_lines.duplicate(),
		"p1_shader_ready": _p1_mat != null and _p1_mat.shader != null,
		"p1_mix_amount": _p1_mix_amount,
		"p1_zoom": _p1_zoom,
		"p1_frame_rect": _p1_frame.get_rect() if _p1_frame != null else Rect2(),
		"p4_rift_window_rect": _pg2_p4_rift_window.get_rect() if _pg2_p4_rift_window != null else Rect2(),
		"p4_rift_zoom": _p4_rift_zoom,
		"p4_muguan_zoom": _p4_muguan_zoom,
		"p4_muguan_lit_eyes": _p4_muguan_lit_eyes,
		"p5_muguan_zoom": _p5_muguan_zoom,
		"p5_muguan_scythe_deg": _p5_muguan_scythe_deg,
		"p7_zoom": _p7_zoom,
		"p7_zoom_max": P7_ZOOM_MAX,
		"p7_eye_region": _p7_eye_atlas.region if _p7_eye_atlas != null else Rect2(),
		"p9_step_index": _p9_step_index,
		"p9b_singularity": SINGULARITY_CENTER,
		"p9b_frame_bend": _p9b_frame_bend,
		"p10_singularity": P10_SINGULARITY,
		"p10_collapse_u": _p10_collapse_u,
		"p10_wedges_visible": p10_wedges_vis,
		"p10_shards_amount": _p10_shards.amount if _p10_shards != null else 0,
		"p10_shards_fired": _p10_shards_fired,
		"p11_shards_amount": _p11_shards.amount if _p11_shards != null else 0,
		"p11_shards_fired": _p11_shards_fired,
		"p11_flash_edge_active": _p11_flash_edge != null and _p11_flash_edge.visible,
		"total_shard_particles": (_p10_shards.amount if _p10_shards != null else 0) + (_p11_shards.amount if _p11_shards != null else 0),
	}


func _load_tex(path: String) -> Texture2D:
	if _asset_load_override.is_valid():
		var ov = _asset_load_override.call(path)
		return ov as Texture2D if ov is Texture2D else null
	if not ResourceLoader.exists(path):
		return null
	var res = load(path)
	return res as Texture2D if res is Texture2D else null


func _load_audio(path: String) -> AudioStream:
	if _asset_load_override.is_valid():
		var ov = _asset_load_override.call(path)
		return ov as AudioStream if ov is AudioStream else null
	return _load_optional_audio_safe(path)


## 可选音轨安全加载（分镜 §4.4.1：缺失、.import/.remap 缓存损坏或裸 OGG 损坏均静默返 null，零 Godot 资源报错）
static func _load_optional_audio_safe(path: String) -> AudioStream:
	if path == "":
		return null
	# 1) 优先校验 Godot 导入映射（.import / .remap）：先核实目标二进制缓存头尾与类型完整，损坏时绝不调 ResourceLoader.load 刷错
	for suffix in [".import", ".remap"]:
		var meta_path: String = path + suffix
		if FileAccess.file_exists(meta_path):
			var remap_path := _extract_import_remap_path(meta_path)
			if remap_path == "" or not _is_valid_imported_audio_cache(remap_path):
				return null
			if not ResourceLoader.exists(path):
				return null
			var res = ResourceLoader.load(path, "AudioStream", ResourceLoader.CACHE_MODE_REUSE)
			return res as AudioStream if res is AudioStream else null
	# 2) 无导入映射时检查裸 OGG 文件（先走 OggS 页链与 \x01vorbis 头校验，坏文件静默返 null）
	if FileAccess.file_exists(path):
		var raw := FileAccess.get_file_as_bytes(path)
		if not _is_valid_raw_ogg_bytes(raw):
			return null
		var st := AudioStreamOggVorbis.load_from_buffer(raw)
		return st if (st != null and st.get_length() > 0.0) else null
	return null


static func _extract_import_remap_path(meta_path: String) -> String:
	var f := FileAccess.open(meta_path, FileAccess.READ)
	if f == null:
		return ""
	var txt := f.get_as_text()
	f.close()
	var in_remap := false
	for raw_line in txt.split("\n"):
		var line := raw_line.strip_edges()
		if line.begins_with("["):
			in_remap = (line == "[remap]")
			continue
		if not in_remap or not line.begins_with("path="):
			continue
		var val := line.substr(5).strip_edges()
		if val.length() >= 2 and val.begins_with("\"") and val.ends_with("\""):
			return val.substr(1, val.length() - 2)
		return val
	return ""


static func _is_valid_imported_audio_cache(file_path: String) -> bool:
	if not FileAccess.file_exists(file_path):
		return false
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return false
	var flen := f.get_length()
	if flen < 64:
		f.close()
		return false
	var head := f.get_buffer(mini(512, flen))
	f.seek(flen - 4)
	var tail := f.get_buffer(4)
	f.close()
	if head.size() < 32:
		return false
	var magic := head.slice(0, 4).get_string_from_ascii()
	if magic == "RSCC":
		var comp_mode := head.decode_u32(4)
		var uncomp_size := head.decode_u32(12)
		return comp_mode <= 3 and uncomp_size >= 64
	if magic != "RSRC":
		return false
	if tail.get_string_from_ascii() != "RSRC":
		return false
	var be := head.decode_u32(4)
	var u64 := head.decode_u32(8)
	var ver_maj := head.decode_u32(12)
	var ver_fmt := head.decode_u32(20)
	var type_len := head.decode_u32(24)
	if be > 1 or u64 > 1 or ver_maj < 3 or ver_maj > 9 or ver_fmt < 1 or ver_fmt > 20:
		return false
	if type_len < 12 or type_len > 64 or 28 + type_len > head.size():
		return false
	var type_str := head.slice(28, 28 + type_len - 1).get_string_from_ascii()
	if not type_str.begins_with("AudioStream"):
		return false
	if type_str == "AudioStreamOggVorbis":
		if not _bytes_contain_ascii(head, "packet_sequence"):
			return false
	return true


static func _bytes_contain_ascii(haystack: PackedByteArray, needle_str: String) -> bool:
	var needle := needle_str.to_ascii_buffer()
	var nlen := needle.size()
	var hlen := haystack.size()
	if nlen == 0 or hlen < nlen:
		return false
	for i in range(hlen - nlen + 1):
		var matched := true
		for j in range(nlen):
			if haystack[i + j] != needle[j]:
				matched = false
				break
		if matched:
			return true
	return false


static func _is_valid_raw_ogg_bytes(raw: PackedByteArray) -> bool:
	var n := raw.size()
	if n < 64:
		return false
	var off := 0
	var pages := 0
	var has_vorbis_id := false
	while off < n:
		if off + 27 > n:
			return false
		if raw[off] != 0x4F or raw[off + 1] != 0x67 or raw[off + 2] != 0x67 or raw[off + 3] != 0x53:
			return false
		if raw[off + 4] != 0:
			return false
		var seg_count := int(raw[off + 26])
		var header_end := off + 27 + seg_count
		if header_end > n:
			return false
		var body_len := 0
		for i in seg_count:
			body_len += int(raw[off + 27 + i])
		if header_end + body_len > n:
			return false
		if pages == 0:
			if body_len < 30:
				return false
			# Vorbis identification header: 0x01 + "vorbis"
			if raw[header_end] == 0x01 and raw.slice(header_end + 1, header_end + 7).get_string_from_ascii() == "vorbis":
				has_vorbis_id = true
			else:
				return false
		off = header_end + body_len
		pages += 1
	return has_vorbis_id and pages >= 2 and off == n


func _load_assets() -> void:
	# 1) 中段全部定稿 WebP 贴图（R1×4, R2a, R2b, R3, R4, R7, R8, R5a+R5b×3, R9, R10）
	_tex_r1.clear()
	for p in [TEX_R1_1, TEX_R1_2, TEX_R1_3, TEX_R1_4]:
		var tm := _load_tex(p)
		if tm != null:
			_tex_r1.append(tm)
	_tex_r2_mob = _load_tex(TEX_R2_MOB)
	_tex_r2b_lurk = _load_tex(TEX_R2B_LURK)
	_tex_r3_flame = _load_tex(TEX_R3_FLAME)
	_tex_r4_cage = _load_tex(TEX_R4_CAGE)
	_tex_r7_p8a = _load_tex(TEX_R7_P8A)
	_tex_r8_p8b = _load_tex(TEX_R8_P8B)
	_tex_r5_seq.clear()
	for sp in [TEX_R5A_P9, TEX_R5B_1, TEX_R5B_2, TEX_R5B_3]:
		var ts := _load_tex(sp)
		if ts != null:
			_tex_r5_seq.append(ts)
	_tex_r9_p9a = _load_tex(TEX_R9_P9A)
	_tex_r10_p9b = _load_tex(TEX_R10_P9B)

	_mid_assets_ready = (_tex_r1.size() == 4
		and _tex_r2_mob != null and _tex_r2b_lurk != null
		and _tex_r3_flame != null and _tex_r4_cage != null
		and _tex_r7_p8a != null and _tex_r8_p8b != null
		and _tex_r5_seq.size() == 4
		and _tex_r9_p9a != null and _tex_r10_p9b != null)

	if _mid_assets_ready:
		_pg1_p2_img_a.texture = _tex_r1[0]
		_pg1_p2_img_b.texture = _tex_r1[1]
		_pg1_p3_img_a.texture = _tex_r1[2]
		_pg1_p3_img_b.texture = _tex_r1[3]
		_pg2_p4_rift_tex.texture = _tex_r1[3]
		_bind_muguan_textures(_tex_r2b_lurk)
		_pg2_p5_mob.texture = _tex_r2_mob
		_pg3_p6_img.texture = _tex_r3_flame
		# P7 裁切复用 R2a（裂颅）七横眼带（按 1024² 的 (256, 224, 512×114) 等比映射，硬保 ≥480×108 比例）
		var m2_sz := _tex_r2_mob.get_size()
		var sx := m2_sz.x / 1024.0
		var sy := m2_sz.y / 1024.0
		_p7_eye_atlas = AtlasTexture.new()
		_p7_eye_atlas.atlas = _tex_r2_mob
		_p7_eye_atlas.region = Rect2(
			P7_EYE_REGION_1024.position.x * sx,
			P7_EYE_REGION_1024.position.y * sy,
			P7_EYE_REGION_1024.size.x * sx,
			P7_EYE_REGION_1024.size.y * sy
		)
		_pg3_p7_img.texture = _p7_eye_atlas
		_pg3_p8_img.texture = _tex_r4_cage
		_pg4_p8a_img.texture = _tex_r7_p8a
		_pg4_p8b_img.texture = _tex_r8_p8b
		_pg5_p9_img_a.texture = _tex_r5_seq[0]
		_pg5_p9_img_b.texture = _tex_r5_seq[1]
		_pg6_p9a_img.texture = _tex_r9_p9a
		_pg6_p9b_img.texture = _tex_r10_p9b
		if _mid_stage != null:
			_mid_stage.visible = true
		if _mid_placeholder_box != null:
			_mid_placeholder_box.visible = false
	elif ResourceLoader.exists(VIDEO_MID):
		var st = load(VIDEO_MID)
		if st is VideoStream and _video_player != null:
			_video_player.stream = st
			_video_player.visible = true
			if _mid_placeholder_box != null:
				_mid_placeholder_box.visible = false

	# 2) P10 尾帧（第 6 页 P9b 奇点定格）＋ R6 透明收势前景 ＋ P11 R5c 微笑立绘
	var t_end := _load_tex(TEX_MID_END)
	if t_end != null and _p10_end_rect != null:
		_p10_end_rect.texture = t_end
	var t_r6 := _load_tex(TEX_R6_SETTLE)
	if t_r6 != null and _p10_settle_rect != null:
		_p10_settle_rect.texture = t_r6
	var t_r5c := _load_tex(TEX_R5C_PORTRAIT)
	if t_r5c != null and _p11_portrait_rect != null:
		_p11_portrait_rect.texture = t_r5c

	# 3) 可选同步音效轨（缺失静音续播，不回退、不报错）
	var au := _load_audio(AUDIO_SFX)
	if au != null:
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.name = "SfxPlayer"
		_sfx_player.stream = au
		add_child(_sfx_player)
		_sfx_player.play()


func _bind_muguan_textures(tex: Texture2D) -> void:
	if tex == null:
		return
	var sz := tex.get_size()
	var sx := sz.x / 768.0
	var sy := sz.y / 768.0
	_pg2_p4_muguan_body.texture = tex
	if _pg2_p5_muguan_body != null:
		_pg2_p5_muguan_body.texture = tex
		var body_uvs := PackedVector2Array()
		for pt in MUGUAN_BODY_POLY_768:
			body_uvs.append(Vector2(pt.x * sx, pt.y * sy))
		_pg2_p5_muguan_body.uv = body_uvs
	if _pg2_p5_muguan_scythe_poly != null:
		_pg2_p5_muguan_scythe_poly.texture = tex
		var scythe_uvs := PackedVector2Array()
		for pt in MUGUAN_SCYTHE_POLY_768:
			scythe_uvs.append(Vector2(pt.x * sx, pt.y * sy))
		_pg2_p5_muguan_scythe_poly.uv = scythe_uvs
	for i in MUGUAN_EYE_RECTS_768.size():
		var er: Rect2 = MUGUAN_EYE_RECTS_768[i]
		var reg := Rect2(er.position.x * sx, er.position.y * sy, er.size.x * sx, er.size.y * sy)
		var at4 := AtlasTexture.new()
		at4.atlas = tex
		at4.region = reg
		_pg2_p4_muguan_eyes[i].texture = at4
		var at5 := AtlasTexture.new()
		at5.atlas = tex
		at5.region = reg
		_pg2_p5_muguan_eyes[i].texture = at5


func _sync_visuals() -> void:
	var next_phase := phase_at(_t)
	# 预载信号（v0.5 第 4.4 节）：正常于 18.5s（P9b 遮挡期）发一次；进入 P10 露底前防漏补发（在隐藏 _mid_layer 之前）
	if _t >= PREPARE_TIME or next_phase == Phase.P10 or next_phase == Phase.P11:
		_emit_transform_prepare()

	_phase = next_phase
	_p1_layer.visible = (_phase == Phase.P1)
	_mid_layer.visible = (_phase == Phase.MID)
	_p10_layer.visible = (_phase == Phase.P10)
	_p11_layer.visible = (_phase == Phase.P11)

	if _phase == Phase.MID:
		if _video_player != null and _video_player.stream != null and not _mid_started:
			_mid_started = true
			_video_player.speed_scale = 1.0 / maxf(Engine.time_scale, 0.001)
			_video_player.play()
	elif _mid_started:
		_mid_started = false
		if _video_player != null:
			_video_player.stop()

	_sync_panel_placeholder()
	_update_phase_p1()
	_update_phase_mid()
	_update_phase_p10()
	_update_phase_p11()
	_sync_sfx_cues()
	_sync_dialogue_cues()


func _update_phase_p1() -> void:
	if _phase != Phase.P1:
		return
	# 0.0–0.30s：实机全屏 (0,0,1280×720) 微弹收束入左格 (48,56,560×440)，同时网点 Shader 从 0→1 显现
	var shrink_u := clampf(_t / P1_SHRINK_SEC, 0.0, 1.0)
	var ease_u := _ease_out_back_subtle(shrink_u)
	var cur_pos := Vector2.ZERO.lerp(P1_TARGET_RECT.position, ease_u)
	var cur_size := STAGE_SIZE.lerp(P1_TARGET_RECT.size, ease_u)
	_p1_frame.position = cur_pos
	_p1_frame.size = cur_size
	var border_w := int(round(lerpf(0.0, 5.0, clampf(shrink_u * 1.4, 0.0, 1.0))))
	var sb := _p1_frame.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.set_border_width_all(border_w)
	_p1_tex_rect.position = Vector2(border_w, border_w)
	_p1_tex_rect.size = Vector2(maxf(cur_size.x - border_w * 2.0, 1.0), maxf(cur_size.y - border_w * 2.0, 1.0))
	_p1_gutter.color.a = clampf(shrink_u * 1.35, 0.0, 1.0)

	# 0.30–2.60s：左格定格，格内缓推 1.00×→1.04×；中央漩涡泛出一丝异样冰蓝暗流
	_p1_mix_amount = clampf(shrink_u * 1.15, 0.0, 1.0)
	var push_u := clampf((_t - P1_SHRINK_SEC) / (PHASE_P1_END - P1_SHRINK_SEC), 0.0, 1.0)
	_p1_zoom = lerpf(1.0, 1.04, push_u)
	if _p1_mat != null:
		_p1_mat.set_shader_parameter("mix_amount", _p1_mix_amount)
		_p1_mat.set_shader_parameter("zoom", _p1_zoom)
		_p1_mat.set_shader_parameter("panel_size", _p1_tex_rect.size)
	if _p1_ice_shimmer != null:
		_p1_ice_shimmer.position = _p1_tex_rect.size * Vector2(0.5, 0.45)
		_p1_ice_shimmer.rotation = _t * 0.9
		_p1_ice_shimmer.color = Color(COLOR_ICE_BLUE.r, COLOR_ICE_BLUE.g, COLOR_ICE_BLUE.b, 0.16 * push_u * (0.7 + 0.3 * sin(_t * 6.5)))


## 中段动态漫画 6 页完整调度（2.6–19.5s，对应分镜 v0.3 第 2.2 节）
func _update_phase_mid() -> void:
	if _phase != Phase.MID or not _mid_assets_ready or _mid_stage == null:
		return
	var show_p1 := _t < 6.0
	var show_p2 := _t >= 6.0 and _t < 9.2
	var show_p3 := _t >= 9.2 and _t < 12.1
	var show_p4 := _t >= 12.1 and _t < 14.5
	var show_p5 := _t >= 14.5 and _t < 17.0
	var show_p6 := _t >= 17.0

	_page1.visible = show_p1
	_page2.visible = show_p2
	_page3.visible = show_p3
	_page4.visible = show_p4
	_page5.visible = show_p5
	_page6.visible = show_p6

	if show_p1:
		_update_mid_page1()
	elif show_p2:
		_update_mid_page2()
	elif show_p3:
		_update_mid_page3()
	elif show_p4:
		_update_mid_page4()
	elif show_p5:
		_update_mid_page5()
	elif show_p6:
		_update_mid_page6()


func _update_mid_page1() -> void:
	# 第 1 页：P2 (2.6–4.3s) 漩涡倒旋 → P3 (4.3–6.0s) 异变浆脉把白边框蚀融扭曲变形、右格歪斜下沉 14px
	var in_p3 := _t >= 4.3
	var p2_u := clampf((_t - 2.6) / 1.7, 0.0, 1.0)
	var slide_u := _ease_out_back_subtle(clampf((_t - 2.6) / 0.12, 0.0, 1.0))
	var p2_base := Vector2(lerpf(760.0, 632.0, slide_u), 56.0)

	# P2：R1-1 → R1-2 图接图交叉叠化＋缓推上限 1.00×→1.10×
	_pg1_p2_img_b.modulate.a = clampf((_t - 3.25) / 0.45, 0.0, 1.0)
	var z2 := lerpf(1.0, 1.10, p2_u)
	_set_zoom_rect(_pg1_p2_img_a, Vector2(590, 430), z2)
	_set_zoom_rect(_pg1_p2_img_b, Vector2(590, 430), z2)

	if not in_p3:
		_page1.position = Vector2.ZERO
		_pg1_p2_frame.position = p2_base
		_pg1_p2_frame.rotation_degrees = 0.0
		_pg1_p3_frame.visible = false
		_pg1_melt_layer.visible = false
		_set_frame_border_color(_pg1_left_frame, COLOR_PAPER)
		_set_frame_border_color(_pg1_p2_frame, COLOR_PAPER)
	else:
		var p3_lt := _t - 4.3  # 0.0 .. 1.7s
		var p3_u := clampf(p3_lt / 1.7, 0.0, 1.0)
		var pop3 := _ease_out_back_subtle(clampf(p3_lt / 0.12, 0.0, 1.0))
		_pg1_p3_frame.visible = true
		_pg1_p3_frame.position = Vector2(48.0, lerpf(560.0, 512.0, pop3))
		# R1-3 → R1-4 异变喷涌，推镜上限 1.00×→1.08×（峰值 1.249× < 1.33×）
		_pg1_p3_img_b.modulate.a = clampf((p3_lt - 0.60) / 0.45, 0.0, 1.0)
		var z3 := lerpf(1.0, 1.08, p3_u)
		_set_zoom_rect(_pg1_p3_img_a, Vector2(1174, 158), z3)
		_set_zoom_rect(_pg1_p3_img_b, Vector2(1174, 158), z3)

		# 主题①起爆：5px 高频微震 + 右格歪斜下沉 14px + 粘稠黑紫浆脉动态蚀融扭曲白边框
		var amp := lerpf(5.0, 2.5, p3_u)
		_page1.position = Vector2(sin(p3_lt * 175.0) * amp, cos(p3_lt * 205.0) * amp * 0.78)
		var slip := clampf((p3_lt - 0.22) / 0.58, 0.0, 1.0)
		_pg1_p2_frame.position = Vector2(632.0 + slip * 5.0, 56.0 + slip * 14.0)
		_pg1_p2_frame.rotation_degrees = slip * 2.1
		var warp_col := COLOR_PAPER.lerp(COLOR_ABYSS_PURPLE, clampf(p3_u * 1.15, 0.0, 0.90))
		_set_frame_border_color(_pg1_left_frame, warp_col)
		_set_frame_border_color(_pg1_p2_frame, warp_col)
		_set_frame_border_color(_pg1_p3_frame, COLOR_PURPLE_BRIGHT)

		_pg1_melt_layer.visible = true
		for i in _pg1_melt_lines.size():
			var ln: Line2D = _pg1_melt_lines[i]
			var base_pts: PackedVector2Array = _pg1_melt_base_pts[i]
			var warped := PackedVector2Array()
			var wave_amp := 9.5 * p3_u
			for j in base_pts.size():
				var bp := base_pts[j]
				var phase_w := float(j) * 1.25 + float(i) * 1.9 + p3_lt * 7.5
				var off := Vector2(sin(phase_w) * wave_amp * 0.65, cos(phase_w * 1.3) * wave_amp)
				warped.append(bp + off)
			ln.points = warped
			var core := ln.get_node_or_null("MeltCore") as Line2D
			if core != null:
				core.points = warped
			var thresh := float(i) * 0.07
			ln.modulate.a = clampf((p3_u - thresh) / 0.22, 0.0, 1.0)
		for b_i in _pg1_melt_blobs.size():
			var blob: Polygon2D = _pg1_melt_blobs[b_i]
			var bu := clampf((p3_u - 0.12 - float(b_i) * 0.08) / 0.35, 0.0, 1.0)
			blob.scale = Vector2(lerpf(0.2, 1.15, bu), lerpf(0.2, 1.35, bu))
			blob.modulate.a = bu * 0.88


func _update_mid_page2() -> void:
	# 第 2 页：P4 (6.0–7.3s) 程序矢量深渊底＋限定裂隙窗 (160,250,960×220)＋幕冠 11 眼逐亮＋3 碎格 →
	#          P5 (7.3–9.2s) 幕冠背景层＋集中线＋裂颅 R2a 破框出格急放
	var in_p5 := _t >= 7.3
	var p4_lt := clampf(_t - 6.0, 0.0, 1.3)
	var p4_u := clampf(p4_lt / 1.3, 0.0, 1.0)
	_pg2_p4_root.visible = true

	# P4 限定裂隙窗内 R1-4 缓推 1.00×→1.10×（严禁超区铺满全屏）
	_p4_rift_zoom = lerpf(1.0, 1.10, p4_u)
	_set_zoom_rect(_pg2_p4_rift_tex, P4_RIFT_WINDOW_RECT.size, _p4_rift_zoom)

	# P4 幕冠层：基准框 (340,195,600×600) 裁进裂隙窗，缓推 1.00×→1.08×，整体 35% 亮度，11 眼于 6.2–6.8s 从左到右逐只点亮
	_p4_muguan_zoom = lerpf(1.0, P4_MUGUAN_ZOOM_MAX, p4_u)
	_pg2_p4_muguan_wrap.scale = Vector2.ONE * _p4_muguan_zoom
	var lit_count := 0
	var span := P4_EYE_LIGHT_END - P4_EYE_LIGHT_START
	var eye_n := MUGUAN_EYE_RECTS_768.size()
	for i in eye_n:
		var eye_start := P4_EYE_LIGHT_START + float(i) * (span / float(eye_n))
		var eu := clampf((_t - eye_start) / 0.10, 0.0, 1.0)
		var pulse := 0.86 + 0.14 * sin(_t * 12.0 + float(i) * 0.9)
		_pg2_p4_muguan_eyes[i].modulate = Color(1.0, 1.0, 1.0, eu * pulse)
		if eu > 0.05:
			lit_count += 1
	_p4_muguan_lit_eyes = lit_count

	# P4 前景程序绘制的畸变巨影（裂颅轮廓当场拉长错位、伸出不对称多爪与骨刺）
	var m_u := clampf((p4_lt - 0.15) / 0.95, 0.0, 1.0)
	_pg2_p4_morph_shadow.scale = Vector2(lerpf(0.62, 1.24, m_u), lerpf(0.54, 1.18, m_u))
	_pg2_p4_morph_shadow.rotation_degrees = sin(p4_lt * 9.0) * 3.5
	_pg2_p4_morph_shadow.modulate.a = clampf(m_u * 1.4, 0.0, 0.72)

	# P4 3 块畸变残格斜向扯离抖动（1.00× 无放大）
	var dirs := [Vector2(-56.0, -42.0), Vector2(52.0, -38.0), Vector2(-10.0, 68.0)]
	var rots := [-4.6, 4.2, -2.4]
	for i in _pg2_p4_shards.size():
		var sh: Node2D = _pg2_p4_shards[i]
		var jitter := Vector2(sin(p4_lt * 135.0 + i * 2.1), cos(p4_lt * 160.0 - i)) * (3.2 if not in_p5 else 0.0)
		sh.position = dirs[i] * p4_u + jitter
		sh.rotation_degrees = rots[i] * p4_u
	_pg2_p4_root.modulate.a = 1.0 if not in_p5 else 0.38

	_pg2_p5_root.visible = in_p5
	if not in_p5:
		_page2.position = Vector2.ZERO
		return

	var p5_lt := _t - 7.3  # 0.0 .. 1.9s
	# 前 1.65s 急放 0.86×→1.14×（基准 736² → 实显 633²→840²），自左下扑向右上逐拍遮蔽幕冠，末 0.25s 压迫顿帧
	var rush_u := clampf(p5_lt / 1.65, 0.0, 1.0)
	var ease_rush := 1.0 - pow(1.0 - rush_u, 1.95)
	var r2_scale := lerpf(0.86, 1.14, ease_rush)
	var base_sz := Vector2(736.0, 736.0)
	var cur_sz := base_sz * r2_scale
	_pg2_p5_mob.size = cur_sz
	_pg2_p5_mob.position = (STAGE_SIZE - cur_sz) * 0.5 + Vector2(lerpf(-150.0, -58.0, ease_rush), lerpf(130.0, 28.0, ease_rush))

	# P5 幕冠背景层：基准框 (614,26,400×400) 裁进格内区，缓推 1.00×→1.05×，不随震屏放大；右镰式骨臂独立缓缓举起
	var p5_u := clampf(p5_lt / 1.9, 0.0, 1.0)
	_p5_muguan_zoom = lerpf(1.0, P5_MUGUAN_ZOOM_MAX, p5_u)
	_pg2_p5_muguan_wrap.scale = Vector2.ONE * _p5_muguan_zoom
	var scythe_u := clampf(p5_lt / 1.65, 0.0, 1.0)
	var scythe_ease := scythe_u * scythe_u * (3.0 - 2.0 * scythe_u)
	_p5_muguan_scythe_deg = lerpf(P5_MUGUAN_SCYTHE_START_DEG, P5_MUGUAN_SCYTHE_END_DEG, scythe_ease)
	if _pg2_p5_muguan_scythe_pivot != null:
		_pg2_p5_muguan_scythe_pivot.rotation_degrees = _p5_muguan_scythe_deg
		_pg2_p5_muguan_scythe_pivot.position = _p5_muguan_scythe_base_pos + Vector2(0.0, lerpf(4.0, -10.0, scythe_ease))
	for i in _pg2_p5_muguan_eyes.size():
		var flicker := 0.88 + 0.12 * sin(p5_lt * 14.0 + float(i) * 0.7)
		_pg2_p5_muguan_eyes[i].modulate = Color(1.0, 1.0, 1.0, flicker)

	var hold := p5_lt >= 1.65
	var shake_amp := 0.0 if hold else 8.0 * pow(clampf(1.0 - p5_lt / 1.50, 0.0, 1.0), 1.35)
	_page2.position = Vector2(sin(p5_lt * 190.0) * shake_amp, cos(p5_lt * 220.0) * shake_amp * 0.85)
	_pg2_p5_rays.rotation_degrees = p5_lt * 7.5


func _update_mid_page3() -> void:
	# 第 3 页：P6 (9.2–10.1s) 黑炎劈落 → P7 (10.1–10.9s) 裂颅七横眼（急推锁定 1.10×、留白） → P8 (10.9–12.1s) 黑炎狱落地对峙
	var in_p7 := _t >= 10.1
	var in_p8 := _t >= 10.9

	# P6 (9.2–10.1s)：右上高空狠砸入场，格内急掠上限 1.00×→1.07×，火舌越出格框左下角
	var p6_lt := clampf(_t - 9.2, 0.0, 0.9)
	var pop6 := _ease_out_back_subtle(clampf(p6_lt / 0.11, 0.0, 1.0))
	_pg3_p6_frame.visible = true
	_pg3_p6_frame.position = Vector2(lerpf(560.0, 340.0, pop6), lerpf(-20.0, 36.0, pop6))
	_pg3_p6_flame_out.visible = true
	_pg3_p6_flame_core.visible = true
	var f_slide := Vector2(lerpf(180.0, 0.0, pop6), lerpf(-45.0, 0.0, pop6))
	_pg3_p6_flame_out.position = f_slide
	_pg3_p6_flame_core.position = f_slide
	_pg3_p6_speed.visible = true
	_set_zoom_rect(_pg3_p6_img, Vector2(870, 210), lerpf(1.0, 1.07, p6_lt / 0.9), Vector2(lerpf(16.0, -16.0, p6_lt / 0.9), 0.0))

	# P7 (10.1–10.9s)：眼部横条格＋严格锁定 1.00×→1.10× 急推上限＋首 2 帧（60 Hz）黑白反色闪
	_pg3_p7_frame.visible = in_p7
	if in_p7:
		var p7_lt := clampf(_t - 10.1, 0.0, 0.8)
		var pop7 := _ease_out_back_subtle(clampf(p7_lt / 0.10, 0.0, 1.0))
		_pg3_p7_frame.position = Vector2(lerpf(180.0, 370.0, pop7), 276.0)
		_p7_zoom = lerpf(1.0, P7_ZOOM_MAX, clampf(p7_lt / 0.8, 0.0, 1.0))
		_set_zoom_rect(_pg3_p7_img, Vector2(530, 110), _p7_zoom)
		if _pg3_p7_mat != null:
			_pg3_p7_mat.set_shader_parameter("invert_amount", 1.0 if p7_lt < P7_FLASH_SEC else 0.0)

	# P8 (10.9–12.1s)：黑炎狱落地对峙 (96, 412, 860×276)，推镜上限 1.00×→1.07×＋冰蓝黑炎边缘跃动
	_pg3_p8_frame.visible = in_p8
	_pg3_p8_flame_rim.visible = in_p8
	if in_p8:
		var p8_lt := clampf(_t - 10.9, 0.0, 1.2)
		var pop8 := _ease_out_back_subtle(clampf(p8_lt / 0.10, 0.0, 1.0))
		var shake8 := 4.5 * clampf(1.0 - p8_lt / 0.30, 0.0, 1.0)
		_pg3_p8_frame.position = Vector2(96.0 + sin(p8_lt * 190.0) * shake8, lerpf(500.0, 412.0, pop8) + cos(p8_lt * 210.0) * shake8 * 0.7)
		_set_zoom_rect(_pg3_p8_img, Vector2(850, 266), lerpf(1.0, 1.07, p8_lt / 1.2))
		_pg3_p8_flame_rim.default_color = Color(COLOR_ICE_BLUE.r, COLOR_ICE_BLUE.g, COLOR_ICE_BLUE.b, 0.58 + 0.30 * sin(p8_lt * 22.0))


func _update_mid_page4() -> void:
	# 第 4 页：P8a (12.1–13.3s) 化形突袭×捕食初现 → P8b (13.3–14.5s) 捕食噬臂·化形反噬
	var in_p8b := _t >= 13.3
	var p8a_lt := clampf(_t - 12.1, 0.0, 1.2)
	var pop8a := _ease_out_back_subtle(clampf(p8a_lt / 0.10, 0.0, 1.0))
	var shake8a := 5.0 * clampf(1.0 - p8a_lt / 0.32, 0.0, 1.0) if not in_p8b else 0.0
	_pg4_p8a_frame.position = Vector2(lerpf(12.0, 48.0, pop8a) + sin(p8a_lt * 185.0) * shake8a, 44.0 + cos(p8a_lt * 205.0) * shake8a * 0.75)
	_set_zoom_rect(_pg4_p8a_img, Vector2(770, 330), lerpf(1.0, 1.06, p8a_lt / 1.2))

	_pg4_p8b_gutter.visible = in_p8b
	_pg4_p8b_frame.visible = in_p8b
	_pg4_p8b_suction.visible = in_p8b
	if not in_p8b:
		_page4.position = Vector2.ZERO
		return

	var p8b_lt := clampf(_t - 13.3, 0.0, 1.2)
	var pop8b := _ease_out_back_subtle(clampf(p8b_lt / 0.11, 0.0, 1.0))
	var slide_off := Vector2(lerpf(130.0, 0.0, pop8b), lerpf(42.0, 0.0, pop8b))
	_pg4_p8b_gutter.position = Vector2(430.0, 334.0) + slide_off
	_pg4_p8b_frame.position = Vector2(440.0, 344.0) + slide_off
	_set_zoom_rect(_pg4_p8b_img, Vector2(782, 330), lerpf(1.0, 1.08, p8b_lt / 1.2))
	var shake := 6.0 * clampf(1.0 - p8b_lt / 0.45, 0.0, 1.0)
	_page4.position = Vector2(sin(p8b_lt * 180.0) * shake, cos(p8b_lt * 210.0) * shake * 0.8)


func _update_mid_page5() -> void:
	# 第 5 页（P9 暴食之王发动特写，14.5–17.0s，2.5s）：4 张递进静图（R5a + R5b-1~3）＋实时暴食黑蓝旋涡＋唯一金瞳锐芒
	# 末 0.30s（16.70–17.00s）全部背景噪点骤停静音蓄力
	var lt := clampf(_t - P9_START, 0.0, P9_DURATION)
	var silent_hold := lt >= 2.20
	var pop := _ease_out_back_subtle(clampf(lt / 0.10, 0.0, 1.0))
	var shake := 0.0 if silent_hold else 6.5 * clampf(1.0 - lt / 0.30, 0.0, 1.0)
	_pg5_p9_frame.position = Vector2(60.0 + sin(lt * 195.0) * shake, lerpf(132.0, 94.0, pop) + cos(lt * 215.0) * shake * 0.7)

	# 4 拍递进叠化（0.0–2.20s 走完 R5a→R5b-1→R5b-2→R5b-3，末 0.30s 锁死 R5b-3 蓄力定格）
	var prog := clampf(lt / 2.20, 0.0, 1.0) * 3.0
	var idx_a := clampi(int(floor(prog)), 0, 2)
	var idx_b := idx_a + 1
	var frac := clampf(prog - float(idx_a), 0.0, 1.0)
	_p9_step_index = 3 if silent_hold else clampi(int(round(prog)), 0, 3)
	if _tex_r5_seq.size() == 4:
		_pg5_p9_img_a.texture = _tex_r5_seq[idx_a]
		_pg5_p9_img_b.texture = _tex_r5_seq[idx_b]
		_pg5_p9_img_b.modulate.a = 1.0 if silent_hold else frac

	var zoom := lerpf(1.0, 1.07, clampf(lt / P9_DURATION, 0.0, 1.0))
	_set_zoom_rect(_pg5_p9_img_a, Vector2(1150, 522), zoom)
	_set_zoom_rect(_pg5_p9_img_b, Vector2(1150, 522), zoom)

	# 实时掌心暴食黑蓝旋涡光环（对齐 R5a 右掌心位置 ~(768, 396)，末 0.30s 骤停定格蓄力）
	_pg5_vortex_root.visible = true
	var spin_t := 2.20 if silent_hold else lt
	var v_env := clampf(lt / 0.45, 0.0, 1.0) * (0.45 if silent_hold else 1.0)
	for i in _pg5_vortex_rings.size():
		var ring: Polygon2D = _pg5_vortex_rings[i]
		var dir := -1.0 if (i % 2 == 0) else 1.0
		ring.rotation = spin_t * (2.6 + float(i) * 1.4) * dir
		var sc := lerpf(0.62, 1.18, clampf(spin_t / 2.20, 0.0, 1.0)) * (0.85 if silent_hold else 1.0)
		ring.scale = Vector2.ONE * sc
		ring.modulate.a = v_env * (0.72 if i == 0 else (0.58 if i == 1 else 0.82))

	# A1 唯一金瞳锐芒（#F2C94C，对齐 R5a 右眼位置 ~(368, 56)，lt 0.75–2.20s 绽出后在静默蓄力期留一缕冷芒）
	var gold_on := lt >= 0.72
	_pg5_gold_root.visible = gold_on
	if gold_on:
		var gu := clampf((lt - 0.72) / 1.48, 0.0, 1.0)
		var g_env := 0.55 if silent_hold else sin(clampf(gu, 0.0, 1.0) * PI)
		var g_sz := Vector2.ONE * lerpf(56.0, 132.0, g_env)
		_pg5_gold_glow.size = g_sz
		_pg5_gold_glow.position = -g_sz * 0.5
		_pg5_gold_glow.modulate = Color(COLOR_GOLD_EYE.r, COLOR_GOLD_EYE.g, COLOR_GOLD_EYE.b, g_env * 0.75)
		_pg5_gold_star.scale = Vector2.ONE * lerpf(0.32, 0.96, g_env)
		_pg5_gold_star.rotation_degrees = -12.0 + spin_t * 6.0
		_pg5_gold_star.color = Color(COLOR_GOLD_EYE.r, COLOR_GOLD_EYE.g, COLOR_GOLD_EYE.b, minf(g_env * 1.25, 0.95))


func _update_mid_page6() -> void:
	# 第 6 页：P9a (17.0–18.2s) 暴食全面吞两只怪 → P9b (18.2–19.5s) 收进胃袋、奇点吸弯格框
	# 18.5s 发 lobby_transform_prepare；末 0.15s (19.35–19.50s) 震屏归零像素对齐 rift4_mid_end.webp 移交 P10
	var in_p9b := _t >= 18.2
	var p9a_lt := clampf(_t - 17.0, 0.0, 1.2)
	if _pg6_p9a_mat != null:
		_pg6_p9a_mat.set_shader_parameter("invert_amount", 1.0 if (not in_p9b and p9a_lt < 0.05) else 0.0)
	var z9a := lerpf(1.06, 1.0, clampf(p9a_lt / 0.25, 0.0, 1.0)) if not in_p9b else 1.0
	_pg6_p9a_frame.position = Vector2(48.0, 40.0)
	_set_zoom_rect(_pg6_p9a_img, Vector2(750, 338), z9a)
	_pg6_p9a_flow.visible = not in_p9b

	_pg6_p9b_gutter.visible = in_p9b
	_pg6_p9b_frame.visible = in_p9b
	if not in_p9b:
		var shake_a := 8.0 * pow(clampf(1.0 - p9a_lt / 0.48, 0.0, 1.0), 1.5)
		_page6.position = Vector2(sin(p9a_lt * 210.0) * shake_a, cos(p9a_lt * 235.0) * shake_a * 0.85)
		_pg6_p9b_pull.visible = false
		_p9b_frame_bend = 0.0
		_sync_page6_bent_frames(0.0, Vector2.ZERO)
		return

	var p9b_lt := clampf(_t - 18.2, 0.0, 1.3)
	var settle := p9b_lt >= 1.15  # 末 0.15s (19.35–19.50s) 稳帧零震对齐 rift4_mid_end.webp
	var pop9b := 1.0 if settle else _ease_out_back_subtle(clampf(p9b_lt / 0.11, 0.0, 1.0))
	var slide := Vector2(lerpf(80.0, 0.0, pop9b), lerpf(-32.0, 0.0, pop9b))
	_pg6_p9b_gutter.position = Vector2(330.0, 316.0) + slide
	_pg6_p9b_frame.position = Vector2(340.0, 326.0) + slide
	var z9b := 1.0 if settle else lerpf(1.06, 1.0, clampf(p9b_lt / 0.40, 0.0, 1.0))
	_set_zoom_rect(_pg6_p9b_img, Vector2(882, 348), z9b)

	# 奇点余势拉弯第 6 页 P9a/P9b 白色漫画格框向 SINGULARITY_CENTER (702,512) 收拢，并在末 0.15s 锁帧移交 P10
	_p9b_frame_bend = 1.0 if settle else clampf((p9b_lt - 0.10) / 0.95, 0.0, 1.0)
	_sync_page6_bent_frames(_p9b_frame_bend, slide)

	if settle:
		_page6.position = Vector2.ZERO
		_pg6_p9b_pull.visible = false
	else:
		var shake_b := 9.0 * pow(clampf(1.0 - p9b_lt / 0.55, 0.0, 1.0), 1.5)
		_page6.position = Vector2(sin(p9b_lt * 200.0) * shake_b, cos(p9b_lt * 240.0) * shake_b * 0.85)
		_pg6_p9b_pull.visible = true
		var pu := clampf(p9b_lt / 1.15, 0.0, 1.0)
		_pg6_p9b_pull.scale = Vector2.ONE * lerpf(1.25, 0.45, pu)
		_pg6_p9b_pull.rotation = p9b_lt * 3.8
		_pg6_p9b_pull.modulate.a = clampf(1.0 - pu * 0.65, 0.0, 0.85)


func _update_phase_p10() -> void:
	if _phase != Phase.P10:
		if _p10_shards != null and _p10_shards.emitting:
			_p10_shards.emitting = false
		return

	var lt := _t - PHASE_MID_END  # 0.0 .. 2.3s（19.50–21.80s）
	# 1) 19.50–19.60s：全屏反色冲击帧＋12px 重震屏
	var invert_amt := 1.0 if lt < 0.10 else clampf(1.0 - (lt - 0.10) / 0.06, 0.0, 1.0)
	if _p10_wedge_mat != null:
		_p10_wedge_mat.set_shader_parameter("invert_amount", invert_amt)

	var shake_amp := 0.0
	if lt < 0.45:
		shake_amp = 12.0 * pow(1.0 - lt / 0.45, 1.6)
	_p10_wedges_root.position = Vector2(
		sin(lt * 195.0) * shake_amp,
		cos(lt * 235.0) * shake_amp * 0.85
	)

	# 2) 主题②高潮：第 6 页被暴食奇点撕成 8 块径向锯齿残页，先微裂再高速向心旋转吸入坍缩（19.5–20.8s），实时露底层 Map004
	var collapse_u := clampf((lt - 0.24) / 1.06, 0.0, 1.0)
	_p10_collapse_u = collapse_u
	for i in _p10_wedges.size():
		var w: Node2D = _p10_wedges[i]
		var d_off := _p10_wedge_delays[i]
		var local_u := clampf((lt - (0.20 + d_off)) / 0.96, 0.0, 1.0)
		var ease_in := local_u * local_u * (2.4 - 1.4 * local_u)
		var sc := lerpf(1.0, 0.0, ease_in)
		var vis := sc > 0.015 and lt < 1.32
		w.visible = vis
		if vis:
			var crack_push := 0.0
			if lt < 0.28:
				crack_push = lerpf(0.0, 18.0, clampf(lt / 0.28, 0.0, 1.0))
			else:
				crack_push = lerpf(18.0, 0.0, clampf(local_u * 1.6, 0.0, 1.0))
			w.position = P10_SINGULARITY + _p10_wedge_dirs[i] * crack_push
			w.scale = Vector2.ONE * sc
			w.rotation = _p10_wedge_spins[i] * ease_in
			var alpha := clampf(1.0 - clampf((local_u - 0.72) / 0.28, 0.0, 1.0), 0.0, 1.0)
			w.modulate = Color(1.0, 1.0, 1.0, alpha)

	# 3) 全屏漆黑冰蓝暴食坍缩环（19.50–20.85s，先胀开再坍缩消隐）
	var vortex_on := lt < 1.36
	_p10_vortex_root.visible = vortex_on
	if vortex_on:
		var vu := clampf(lt / 1.36, 0.0, 1.0)
		var expand_s := lerpf(0.25, 1.35, clampf(lt / 0.30, 0.0, 1.0)) if lt < 0.30 else lerpf(1.35, 0.04, clampf((lt - 0.30) / 1.06, 0.0, 1.0))
		var v_alpha := clampf(1.0 - clampf((vu - 0.76) / 0.24, 0.0, 1.0), 0.0, 1.0)
		_p10_vortex_outer.scale = Vector2.ONE * expand_s
		_p10_vortex_outer.rotation = -lt * 5.2
		_p10_vortex_outer.color = Color(COLOR_ICE_BLUE.r, COLOR_ICE_BLUE.g, COLOR_ICE_BLUE.b, v_alpha * 0.78)
		_p10_vortex_mid.scale = Vector2.ONE * (expand_s * 0.80)
		_p10_vortex_mid.rotation = lt * 7.0
		_p10_vortex_mid.color = Color(COLOR_ABYSS_PURPLE.r, COLOR_ABYSS_PURPLE.g, COLOR_ABYSS_PURPLE.b, v_alpha * 0.86)
		_p10_vortex_core.scale = Vector2.ONE * (expand_s * 0.56)
		_p10_vortex_core.rotation = -lt * 9.0
		_p10_vortex_core.color = Color(COLOR_INK.r, COLOR_INK.g, COLOR_INK.b, v_alpha * 0.96)

	# 4) 碎页粒子 CPUParticles2D（amount = 96，连同 P11d 20 粒共 116 <= 120）：19.76s 炸散消隐
	if not _p10_shards_fired and lt >= 0.26 and lt < 1.50:
		_p10_shards_fired = true
		_p10_shards.restart()
		_p10_shards.emitting = true

	# 5) R6 透明收势前景（基准 768² 微放 1.00×→1.12× = 768²→860²，20.8–21.8s 柔和消隐）
	var r6_on := lt >= 0.35 and lt < 2.28
	_p10_settle_rect.visible = r6_on
	if r6_on:
		var base_size := Vector2(768.0, 768.0)
		var r6_u := clampf((lt - 0.35) / 1.93, 0.0, 1.0)
		var r6_scale := lerpf(1.00, 1.12, r6_u)
		var r6_alpha := 1.0
		if lt < 0.70:
			r6_alpha = clampf((lt - 0.35) / 0.35, 0.0, 1.0)
		elif lt > 1.30:
			r6_alpha = clampf(1.0 - (lt - 1.30) / 0.98, 0.0, 1.0)
		var cur_sz := base_size * r6_scale
		_p10_settle_rect.size = cur_sz
		_p10_settle_rect.position = (STAGE_SIZE - cur_sz) * 0.5 + Vector2(0.0, lerpf(16.0, -8.0, r6_u))
		_p10_settle_rect.modulate = Color(1.0, 1.0, 1.0, r6_alpha)


func _update_phase_p11() -> void:
	if _phase != Phase.P11:
		if _p11_shards != null and _p11_shards.emitting:
			_p11_shards.emitting = false
		if _p11_flash_edge != null:
			_p11_flash_edge.visible = false
		if _speech_flash_corner != null:
			_speech_flash_corner.visible = false
		_dialogue_layer.modulate.a = 1.0
		return

	var in_p11d := _t >= PHASE_P11D_START
	var p11_elapsed := _t - PHASE_P10_END
	var end_alpha := 1.0
	if _t > TOTAL_DURATION - END_FADE_SEC:
		end_alpha = clampf((TOTAL_DURATION - _t) / END_FADE_SEC, 0.0, 1.0)

	# 底层大厅仅带极轻暗角衬字；P11d 平滑退至 0
	if in_p11d:
		var d_u := clampf((_t - PHASE_P11D_START) / (TOTAL_DURATION - PHASE_P11D_START), 0.0, 1.0)
		_p11_dim.color.a = lerpf(0.18, 0.0, d_u)
	else:
		var enter_a := clampf(p11_elapsed / 0.20, 0.0, 1.0)
		_p11_dim.color.a = 0.20 * enter_a
	_dialogue_layer.modulate.a = end_alpha

	# 左侧斜切破边微笑立绘残格（含右下角唯一冰蓝史莱姆彩蛋）
	_p11_portrait_box.visible = not in_p11d
	if not in_p11d:
		var pop_u := clampf(p11_elapsed / 0.22, 0.0, 1.0)
		var pop_ease := _ease_out_back_subtle(pop_u)
		var base_pos := Vector2(20.0, 150.0).lerp(Vector2(44.0, 132.0), pop_ease)
		if _t >= P11C_START:
			var push_right := clampf((_t - P11C_START) / (PHASE_P11D_START - P11C_START), 0.0, 1.0)
			base_pos.x += lerpf(0.0, 8.0, push_right)
		# P11b 25.7s 单拍 2px 紫蓝框边微闪（严格限于残格破边与气泡外角，正文严禁染色）
		var flash_start := P11B_FLASH_TIME - 0.08
		var flash_end := P11B_FLASH_TIME + 0.18
		var flash_pulse := _t >= flash_start and _t <= flash_end
		var jitter := Vector2.ZERO
		if flash_pulse:
			var pt := _t - flash_start
			jitter = Vector2(sin(pt * 210.0) * 2.0, cos(pt * 170.0) * 1.5)
		_p11_portrait_box.position = base_pos + jitter
		_p11_portrait_box.modulate.a = clampf(pop_u * 2.0, 0.0, 1.0)

		# 残格内立绘极缓前推 1.00×→1.03×
		var p_zoom := lerpf(1.0, 1.03, clampf(p11_elapsed / (PHASE_P11D_START - PHASE_P10_END), 0.0, 1.0))
		_sync_p11_portrait_texture(p_zoom)

		_p11_flash_edge.visible = flash_pulse
		_speech_flash_corner.visible = flash_pulse and _speech_bubble_box.visible
		if flash_pulse:
			var pulse_a := sin(clampf((_t - flash_start) / (flash_end - flash_start), 0.0, 1.0) * PI)
			var mix_col := COLOR_PURPLE_BRIGHT.lerp(COLOR_ICE_BLUE, 0.45)
			_p11_flash_edge.default_color = Color(mix_col.r, mix_col.g, mix_col.b, 0.92 * pulse_a)
			_speech_flash_corner.default_color = Color(COLOR_ICE_BLUE.r, COLOR_ICE_BLUE.g, COLOR_ICE_BLUE.b, 0.88 * pulse_a)

		# P11c 青蓝＋黑炎微尘朝正下方（兑换大厅南门方向）轻飘（纯轻量 Polygon2D，不额外占粒子预算）
		var motes_on := _t >= P11C_START
		for i in _p11_south_motes.size():
			var mote: Polygon2D = _p11_south_motes[i]
			mote.visible = motes_on
			if motes_on:
				var mt := fmod((_t - P11C_START) * (0.48 + float(i % 3) * 0.14) + float(i) * 0.17, 1.0)
				var base_x := 110.0 + float(i) * 44.0
				mote.position = Vector2(base_x + sin(mt * TAU + float(i)) * 18.0, lerpf(320.0, 560.0, mt))
				mote.modulate.a = sin(mt * PI) * 0.78
	else:
		_p11_flash_edge.visible = false
		_speech_flash_corner.visible = false
		for mote in _p11_south_motes:
			mote.visible = false
		# 30.9s：左侧残格与气泡碎成最后 20 片黑白网点纸屑与冰蓝光尘飘散
		if not _p11_shards_fired:
			_p11_shards_fired = true
			_p11_shards.restart()
			_p11_shards.emitting = true


func _sync_panel_placeholder() -> void:
	if _phase == Phase.P1:
		_active_panel = "P1"
		return
	if _phase == Phase.P10:
		_active_panel = "P10"
		return
	if _phase == Phase.P11:
		if _t < P11B_START:
			_active_panel = "P11a"
		elif _t < P11C_START:
			_active_panel = "P11b"
		elif _t < PHASE_P11D_START:
			_active_panel = "P11c"
		else:
			_active_panel = "P11d"
		return
	var matched: Dictionary = MID_PANELS[0]
	for item in MID_PANELS:
		if _t >= float(item.start) and _t < float(item.end):
			matched = item
			break
	_active_panel = str(matched.panel)
	if _mid_placeholder_box != null and _mid_placeholder_box.visible:
		var r: Rect2 = matched.rect
		_mid_placeholder_box.position = r.position
		_mid_placeholder_box.size = r.size
		var sb := _mid_placeholder_box.get_theme_stylebox("panel") as StyleBoxFlat
		if sb != null:
			sb.border_color = matched.accent
		if _mid_placeholder_label != null:
			_mid_placeholder_label.text = _active_panel


func _sync_sfx_cues() -> void:
	for cue in SFX_CUES:
		var cid := str(cue.id)
		var lbl: Label = _sfx_labels.get(cid)
		if lbl == null:
			continue
		var c_start := float(cue.start)
		var c_end := float(cue.end)
		var active := (_t >= c_start and _t < c_end)
		lbl.visible = active
		if not active:
			continue
		var base_pos: Vector2 = cue.pos
		var age := _t - c_start
		var left := c_end - _t
		if str(cue.kind) == "devour":
			# 全片唯一意境字「吞」：前 0.08s 强力砸入，末 0.16s 随吞页一同向心收缩散尽
			var punch := lerpf(1.36, 1.0, clampf(age / 0.08, 0.0, 1.0))
			var suck := lerpf(1.0, 0.55, clampf(1.0 - left / 0.16, 0.0, 1.0)) if left < 0.16 else 1.0
			lbl.scale = Vector2.ONE * (punch * suck)
			lbl.modulate.a = clampf(left / 0.16, 0.0, 1.0)
			lbl.position = base_pos + Vector2(sin(age * 165.0) * 2.8, cos(age * 145.0) * 2.2) * clampf(1.0 - age / 0.18, 0.0, 1.0)
		elif cid == "p2_hum":
			lbl.position = base_pos + Vector2(sin(age * 68.0) * 2.0, cos(age * 54.0) * 1.5)
			lbl.scale = Vector2.ONE
			lbl.modulate.a = 1.0
		elif cid == "p3_sizzle":
			lbl.position = base_pos + Vector2(sin(age * 95.0) * 2.2, cos(age * 115.0) * 1.6)
			lbl.scale = Vector2.ONE * lerpf(1.16, 1.0, clampf(age / 0.08, 0.0, 1.0))
			lbl.modulate.a = 1.0
		elif cid == "p5_roar" or cid == "p9a_boom":
			var amp := 3.0 * clampf(1.0 - age / 0.25, 0.0, 1.0)
			lbl.position = base_pos + Vector2(sin(age * 175.0) * amp, cos(age * 195.0) * amp)
			lbl.scale = Vector2.ONE * lerpf(1.22, 1.0, clampf(age / 0.08, 0.0, 1.0))
			lbl.modulate.a = 1.0
		elif bool(cue.get("sharp", false)):
			var pop := lerpf(1.18, 1.0, clampf(age / 0.07, 0.0, 1.0))
			lbl.scale = Vector2(0.90 * pop, 1.06 * pop)
			lbl.position = base_pos + Vector2(lerpf(16.0, 0.0, clampf(age / 0.10, 0.0, 1.0)), 0.0)
			lbl.modulate.a = 1.0
		else:
			var pop := lerpf(1.16, 1.0, clampf(age / 0.08, 0.0, 1.0))
			lbl.scale = Vector2.ONE * pop
			lbl.position = base_pos
			lbl.modulate.a = 1.0


func _sync_dialogue_cues() -> void:
	_narration_p1_box.visible = false
	_speech_bubble_box.visible = false
	_speech_bubble_wrap.visible = false
	_narration_end_box.visible = false
	_active_dialogue_key = ""
	_active_dialogue_text = ""
	_active_dialogue_speaker = ""

	# P11a～c（21.8–30.9s）期间名签「利姆露」常驻不动、跨句间隙不闪烁
	var in_p11_talk := (_t >= PHASE_P10_END and _t < PHASE_P11D_START)
	_speech_group.visible = in_p11_talk
	_speech_nameplate.visible = in_p11_talk

	for cue in DIALOGUE_CUES:
		var c_start := float(cue.start)
		var c_end := float(cue.end)
		if _t >= c_start and _t < c_end:
			var key := str(cue.key)
			var parsed := parse_rift_line(key)
			var text := str(parsed.text)
			var speaker := str(parsed.speaker) if bool(cue.show_speaker) else ""
			_active_dialogue_key = key
			_active_dialogue_text = text
			_active_dialogue_speaker = speaker
			var style := str(cue.style)
			if style == "narration_p1":
				_narration_p1_label.text = text
				_narration_p1_label.visible_ratio = 1.0
				_narration_p1_box.modulate.a = clampf((_t - c_start) / 0.15, 0.0, 1.0)
				_narration_p1_box.visible = true
			elif style == "speech_bubble":
				if speaker != "":
					_speech_speaker_label.text = speaker
				if _p11_last_bubble_key != key:
					_p11_last_bubble_key = key
				_speech_text_label.text = format_bubble_text(key, text)
				_speech_text_label.visible_ratio = 1.0
				# 正文严禁被紫蓝微闪染色，恒为深墨 #0B0B0E
				_speech_text_label.add_theme_color_override("font_color", COLOR_INK)
				var pop_u := clampf((_t - c_start) / 0.10, 0.0, 1.0)
				var pop_s := lerpf(0.95, 1.0, _ease_out_back_subtle(pop_u))
				_speech_bubble_wrap.scale = Vector2(pop_s, pop_s)
				_speech_bubble_wrap.modulate.a = pop_u
				_speech_bubble_box.modulate.a = 1.0
				_speech_bubble_wrap.visible = true
				_speech_bubble_box.visible = true
			elif style == "narration_end":
				_narration_end_label.text = text
				_narration_end_label.visible_ratio = 1.0
				var fade_in := clampf((_t - c_start) / 0.12, 0.0, 1.0)
				var fade_out := clampf((c_end - _t) / 0.18, 0.0, 1.0)
				_narration_end_box.modulate.a = minf(fade_in, fade_out)
				_narration_end_box.visible = true
			break


func _build_tree() -> void:
	var font := XUI.font()
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.custom_minimum_size = STAGE_SIZE
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_gui_input)
	add_child(_root)

	_stage_layer = Control.new()
	_stage_layer.name = "StageLayer"
	_stage_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage_layer)

	_build_phase_p1()
	_build_phase_mid(font)
	_build_phase_p10()
	_build_phase_p11(font)
	_build_sfx_layer(font)
	_build_dialogue_layer(font)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade_rect)


func _build_phase_p1() -> void:
	_p1_layer = Control.new()
	_p1_layer.name = "PhaseP1"
	_p1_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_p1_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_layer.add_child(_p1_layer)

	_p1_gutter = ColorRect.new()
	_p1_gutter.name = "Gutter"
	_p1_gutter.color = COLOR_INK
	_p1_gutter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_p1_gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p1_layer.add_child(_p1_gutter)

	_p1_frame = Panel.new()
	_p1_frame.name = "LeftPanel"
	_p1_frame.position = P1_TARGET_RECT.position
	_p1_frame.size = P1_TARGET_RECT.size
	_p1_frame.clip_contents = true
	_p1_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p1_frame.add_theme_stylebox_override("panel", _panel_box(COLOR_INK, COLOR_PAPER, 5))
	_p1_layer.add_child(_p1_frame)

	_p1_tex_rect = TextureRect.new()
	_p1_tex_rect.name = "ViewportTex"
	_p1_tex_rect.position = Vector2(5, 5)
	_p1_tex_rect.size = Vector2(550, 430)
	_p1_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_p1_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_p1_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(SHADER_HALFTONE):
		var sh = load(SHADER_HALFTONE)
		if sh is Shader:
			_p1_mat = ShaderMaterial.new()
			_p1_mat.shader = sh
			_p1_mat.set_shader_parameter("mix_amount", 1.0)
			_p1_mat.set_shader_parameter("zoom", 1.0)
			_p1_mat.set_shader_parameter("panel_size", Vector2(550.0, 430.0))
			_p1_mat.set_shader_parameter("purple_color", COLOR_ABYSS_PURPLE)
			_p1_tex_rect.material = _p1_mat
	_p1_frame.add_child(_p1_tex_rect)

	# 中央漩涡一丝异样冰蓝暗流（不改动 comic_halftone.gdshader 默认参数）
	_p1_ice_shimmer = Polygon2D.new()
	_p1_ice_shimmer.name = "P1IceUndercurrent"
	_p1_ice_shimmer.polygon = _ring_arc_poly(42.0, 62.0, 20)
	_p1_ice_shimmer.color = Color(COLOR_ICE_BLUE.r, COLOR_ICE_BLUE.g, COLOR_ICE_BLUE.b, 0.0)
	_p1_frame.add_child(_p1_ice_shimmer)


func _build_phase_mid(font: Font) -> void:
	_mid_layer = Control.new()
	_mid_layer.name = "PhaseMid"
	_mid_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mid_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mid_layer.visible = false
	_stage_layer.add_child(_mid_layer)

	var bg := ColorRect.new()
	bg.name = "MidGutter"
	bg.color = COLOR_INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mid_layer.add_child(bg)

	_video_player = VideoStreamPlayer.new()
	_video_player.name = "Video"
	_video_player.expand = true
	_video_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_video_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video_player.visible = false
	_mid_layer.add_child(_video_player)

	_mid_stage = Control.new()
	_mid_stage.name = "MidComicStage"
	_mid_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mid_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mid_stage.visible = false
	_mid_layer.add_child(_mid_stage)

	_build_mid_page1()
	_build_mid_page2()
	_build_mid_page3()
	_build_mid_page4()
	_build_mid_page5()
	_build_mid_page6()

	_mid_placeholder_box = Panel.new()
	_mid_placeholder_box.name = "MidPlaceholder"
	_mid_placeholder_box.position = Vector2(632, 56)
	_mid_placeholder_box.size = Vector2(600, 440)
	_mid_placeholder_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mid_placeholder_box.add_theme_stylebox_override("panel", _panel_box(Color(0.10, 0.08, 0.16, 1.0), COLOR_ABYSS_PURPLE, 5))
	_mid_layer.add_child(_mid_placeholder_box)

	_mid_placeholder_label = Label.new()
	_mid_placeholder_label.name = "MidPanelTag"
	_mid_placeholder_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mid_placeholder_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mid_placeholder_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mid_placeholder_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mid_placeholder_label.add_theme_font_override("font", font)
	_mid_placeholder_label.add_theme_font_size_override("font_size", 40)
	_mid_placeholder_label.add_theme_color_override("font_color", COLOR_GRAY_LIGHT)
	_mid_placeholder_box.add_child(_mid_placeholder_label)


func _make_comic_panel(parent: Node, tag: String, rect: Rect2, border_col := COLOR_PAPER) -> Dictionary:
	var frame := Panel.new()
	frame.name = tag
	frame.position = rect.position
	frame.size = rect.size
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", _panel_box(COLOR_INK, border_col, 5))
	parent.add_child(frame)

	var inner := Control.new()
	inner.name = "InnerClip"
	inner.position = Vector2(5, 5)
	inner.size = Vector2(maxf(rect.size.x - 10.0, 1.0), maxf(rect.size.y - 10.0, 1.0))
	inner.clip_contents = true
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(inner)

	var tr := TextureRect.new()
	tr.name = "Img"
	tr.position = Vector2.ZERO
	tr.size = inner.size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(tr)
	return {"frame": frame, "inner": inner, "img": tr}


func _build_mid_page1() -> void:
	_page1 = Control.new()
	_page1.name = "Page1_ManaMelt"
	_page1.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mid_stage.add_child(_page1)

	var p1_left := _make_comic_panel(_page1, "Pg1LeftLobby", P1_TARGET_RECT)
	_pg1_left_frame = p1_left.frame
	_pg1_left_tex = p1_left.img
	if _p1_mat != null:
		var mat_copy := _p1_mat.duplicate() as ShaderMaterial
		mat_copy.set_shader_parameter("mix_amount", 1.0)
		mat_copy.set_shader_parameter("zoom", 1.04)
		mat_copy.set_shader_parameter("panel_size", Vector2(550.0, 430.0))
		_pg1_left_tex.material = mat_copy

	var p2 := _make_comic_panel(_page1, "Pg1P2Vortex", Rect2(632, 56, 600, 440))
	_pg1_p2_frame = p2.frame
	_pg1_p2_img_a = p2.img
	_pg1_p2_img_b = TextureRect.new()
	_pg1_p2_img_b.name = "ImgB"
	_pg1_p2_img_b.size = (p2.inner as Control).size
	_pg1_p2_img_b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pg1_p2_img_b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pg1_p2_img_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg1_p2_img_b.modulate.a = 0.0
	(p2.inner as Control).add_child(_pg1_p2_img_b)

	var p3 := _make_comic_panel(_page1, "Pg1P3Burst", Rect2(48, 512, 1184, 168))
	_pg1_p3_frame = p3.frame
	_pg1_p3_img_a = p3.img
	_pg1_p3_img_b = TextureRect.new()
	_pg1_p3_img_b.name = "ImgB"
	_pg1_p3_img_b.size = (p3.inner as Control).size
	_pg1_p3_img_b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pg1_p3_img_b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pg1_p3_img_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg1_p3_img_b.modulate.a = 0.0
	(p3.inner as Control).add_child(_pg1_p3_img_b)
	_pg1_p3_frame.visible = false

	# 主题①：P3 粘稠黑紫异变浆脉沿 P1～P3 白框动态蚀融扭曲（非三阶直线脆裂）
	_pg1_melt_layer = Control.new()
	_pg1_melt_layer.name = "AbyssFrameMelt"
	_pg1_melt_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pg1_melt_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg1_melt_layer.visible = false
	_page1.add_child(_pg1_melt_layer)
	var melt_paths: Array = [
		[Vector2(620, 512), Vector2(616, 444), Vector2(626, 376), Vector2(612, 304), Vector2(624, 224), Vector2(610, 140)],
		[Vector2(622, 510), Vector2(730, 502), Vector2(842, 514), Vector2(960, 500), Vector2(1096, 512), Vector2(1232, 502)],
		[Vector2(614, 510), Vector2(496, 502), Vector2(376, 514), Vector2(260, 500), Vector2(148, 512), Vector2(48, 502)],
		[Vector2(1232, 260), Vector2(1204, 336), Vector2(1228, 412), Vector2(1208, 498)],
		[Vector2(48, 250), Vector2(72, 324), Vector2(52, 404), Vector2(74, 496)],
	]
	for idx in melt_paths.size():
		var pts := PackedVector2Array(melt_paths[idx])
		_pg1_melt_base_pts.append(pts)
		var outer := Line2D.new()
		outer.name = "MeltVein_%d" % idx
		outer.points = pts
		outer.width = 11.0
		outer.default_color = Color(COLOR_ABYSS_DARK.r, COLOR_ABYSS_DARK.g, COLOR_ABYSS_DARK.b, 0.92)
		_pg1_melt_layer.add_child(outer)
		var core := Line2D.new()
		core.name = "MeltCore"
		core.points = pts
		core.width = 4.2
		core.default_color = COLOR_ABYSS_PURPLE if idx % 2 == 0 else COLOR_ICE_BLUE
		outer.add_child(core)
		_pg1_melt_lines.append(outer)

	var blob_pos := [Vector2(620, 498), Vector2(910, 508), Vector2(340, 506), Vector2(1222, 456)]
	for bi in blob_pos.size():
		var blob := Polygon2D.new()
		blob.name = "MeltBlob_%d" % bi
		blob.position = blob_pos[bi]
		blob.polygon = _soft_cloud_poly(Vector2.ZERO, Vector2(26.0, 14.0), 0.15 * float(bi), bi + 3)
		blob.color = COLOR_ABYSS_PURPLE if bi % 2 == 0 else COLOR_ABYSS_DARK
		_pg1_melt_layer.add_child(blob)
		_pg1_melt_blobs.append(blob)


func _build_mid_page2() -> void:
	_page2 = Control.new()
	_page2.name = "Page2_AbyssAndBreakout"
	_page2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page2.visible = false
	_mid_stage.add_child(_page2)

	# P4 根容器：程序矢量深渊底 → 限定裂隙窗 (160,250,960×220)（含 R1-4＋幕冠 11 眼逐亮） → 畸变巨影 → 3 块碎格
	_pg2_p4_root = Control.new()
	_pg2_p4_root.name = "P4AbyssRift"
	_pg2_p4_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pg2_p4_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page2.add_child(_pg2_p4_root)

	# 1) Godot 程序矢量暗紫深渊底（全屏 1280×720，零位图拉伸，彻底规避拉伸 1024×256）
	_pg2_p4_abyss_bg = Control.new()
	_pg2_p4_abyss_bg.name = "P4VectorAbyssBg"
	_pg2_p4_abyss_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pg2_p4_abyss_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p4_root.add_child(_pg2_p4_abyss_bg)

	var abyss_base := ColorRect.new()
	abyss_base.name = "AbyssBase"
	abyss_base.color = COLOR_INK
	abyss_base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	abyss_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p4_abyss_bg.add_child(abyss_base)

	var abyss_halo := Polygon2D.new()
	abyss_halo.name = "AbyssHalo"
	abyss_halo.polygon = _soft_cloud_poly(Vector2(640, 360), Vector2(540, 210), 0.0, 1)
	abyss_halo.color = Color(COLOR_ABYSS_DARK.r, COLOR_ABYSS_DARK.g, COLOR_ABYSS_DARK.b, 0.94)
	_pg2_p4_abyss_bg.add_child(abyss_halo)

	var abyss_core := Polygon2D.new()
	abyss_core.name = "AbyssCore"
	abyss_core.polygon = _soft_cloud_poly(Vector2(640, 360), Vector2(390, 124), -0.05, 5)
	abyss_core.color = Color(COLOR_ABYSS_PURPLE.r, COLOR_ABYSS_PURPLE.g, COLOR_ABYSS_PURPLE.b, 0.34)
	_pg2_p4_abyss_bg.add_child(abyss_core)

	# 2) 中央限定裂隙贴图窗 (160, 250, 960×220)，带 clip_contents 与边缘羽化遮罩
	_pg2_p4_rift_window = Control.new()
	_pg2_p4_rift_window.name = "P4RiftWindow"
	_pg2_p4_rift_window.position = P4_RIFT_WINDOW_RECT.position
	_pg2_p4_rift_window.size = P4_RIFT_WINDOW_RECT.size
	_pg2_p4_rift_window.clip_contents = true
	_pg2_p4_rift_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p4_root.add_child(_pg2_p4_rift_window)

	_pg2_p4_rift_tex = TextureRect.new()
	_pg2_p4_rift_tex.name = "R14RiftBand"
	_pg2_p4_rift_tex.position = Vector2.ZERO
	_pg2_p4_rift_tex.size = P4_RIFT_WINDOW_RECT.size
	_pg2_p4_rift_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pg2_p4_rift_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pg2_p4_rift_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p4_rift_window.add_child(_pg2_p4_rift_tex)

	# D317 幕冠深渊层：基准框 (340, 195, 600×600) 裁进裂隙窗，整体 35% 亮度，11 只群眼独立加法亮层
	_pg2_p4_muguan_wrap = Control.new()
	_pg2_p4_muguan_wrap.name = "P4MuGuanLayer"
	_pg2_p4_muguan_wrap.position = P4_MUGUAN_STAGE_RECT.position - P4_RIFT_WINDOW_RECT.position
	_pg2_p4_muguan_wrap.size = P4_MUGUAN_STAGE_RECT.size
	_pg2_p4_muguan_wrap.pivot_offset = P4_MUGUAN_STAGE_RECT.size * 0.5
	_pg2_p4_muguan_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p4_rift_window.add_child(_pg2_p4_muguan_wrap)

	_pg2_p4_muguan_body = TextureRect.new()
	_pg2_p4_muguan_body.name = "MuGuanSilhouette"
	_pg2_p4_muguan_body.position = Vector2.ZERO
	_pg2_p4_muguan_body.size = P4_MUGUAN_STAGE_RECT.size
	_pg2_p4_muguan_body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pg2_p4_muguan_body.stretch_mode = TextureRect.STRETCH_SCALE
	_pg2_p4_muguan_body.modulate = Color(0.35, 0.25, 0.45, 0.92)
	_pg2_p4_muguan_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p4_muguan_wrap.add_child(_pg2_p4_muguan_body)

	var eye_add_mat := CanvasItemMaterial.new()
	eye_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var p4_ratio := P4_MUGUAN_STAGE_RECT.size / Vector2(768.0, 768.0)
	for i in MUGUAN_EYE_RECTS_768.size():
		var er: Rect2 = MUGUAN_EYE_RECTS_768[i]
		var eye_tr := TextureRect.new()
		eye_tr.name = "MuGuanEye_%d" % i
		eye_tr.position = Vector2(er.position.x * p4_ratio.x, er.position.y * p4_ratio.y)
		eye_tr.size = Vector2(er.size.x * p4_ratio.x, er.size.y * p4_ratio.y)
		eye_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		eye_tr.stretch_mode = TextureRect.STRETCH_SCALE
		eye_tr.material = eye_add_mat
		eye_tr.modulate = Color(1.0, 1.0, 1.0, 0.0)
		eye_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pg2_p4_muguan_wrap.add_child(eye_tr)
		_pg2_p4_muguan_eyes.append(eye_tr)

	# 裂隙窗羽化软边遮罩
	_pg2_p4_rift_feather = TextureRect.new()
	_pg2_p4_rift_feather.name = "RiftWindowFeather"
	_pg2_p4_rift_feather.position = Vector2.ZERO
	_pg2_p4_rift_feather.size = P4_RIFT_WINDOW_RECT.size
	_pg2_p4_rift_feather.texture = _get_feather_mask_tex()
	_pg2_p4_rift_feather.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pg2_p4_rift_feather.stretch_mode = TextureRect.STRETCH_SCALE
	_pg2_p4_rift_feather.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p4_rift_window.add_child(_pg2_p4_rift_feather)

	# 3) 前方程序绘制黑紫畸变巨影（拉长错位、多爪与蠕动骨刺）
	_pg2_p4_morph_shadow = Polygon2D.new()
	_pg2_p4_morph_shadow.name = "P4MorphShadow"
	_pg2_p4_morph_shadow.position = Vector2(640, 396)
	_pg2_p4_morph_shadow.polygon = PackedVector2Array([
		Vector2(-190, 48), Vector2(-120, -24), Vector2(-156, -78), Vector2(-74, -42),
		Vector2(-12, -96), Vector2(46, -48), Vector2(138, -88), Vector2(108, -16),
		Vector2(210, 26), Vector2(124, 62), Vector2(18, 44), Vector2(-88, 72),
	])
	_pg2_p4_morph_shadow.color = Color(COLOR_ABYSS_DARK.r, COLOR_ABYSS_DARK.g, COLOR_ABYSS_DARK.b, 0.72)
	_pg2_p4_root.add_child(_pg2_p4_morph_shadow)

	# 4) 3 块畸变碎格（复用 P1 视口 1280×720，1.00× 无放大，拉开中央裂隙窗完整呈现幕冠 11 眼）
	var shard_polys: Array = [
		[Vector2(0, 0), Vector2(700, 0), Vector2(580, 275), Vector2(0, 315)],
		[Vector2(715, 0), Vector2(1280, 0), Vector2(1280, 295), Vector2(600, 270)],
		[Vector2(0, 395), Vector2(620, 385), Vector2(1280, 415), Vector2(1280, 720), Vector2(0, 720)],
	]
	for idx in shard_polys.size():
		var holder := Node2D.new()
		holder.name = "TornShard_%d" % idx
		_pg2_p4_root.add_child(holder)
		var pts := PackedVector2Array(shard_polys[idx])
		var poly := Polygon2D.new()
		poly.name = "ShardPoly"
		poly.polygon = pts
		if _p1_mat != null:
			var m := _p1_mat.duplicate() as ShaderMaterial
			m.set_shader_parameter("mix_amount", 1.0)
			m.set_shader_parameter("zoom", 1.0)
			m.set_shader_parameter("panel_size", STAGE_SIZE)
			poly.material = m
		holder.add_child(poly)
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		var edge_p := Line2D.new()
		edge_p.name = "AbyssEdge"
		edge_p.points = closed
		edge_p.width = 7.0
		edge_p.default_color = COLOR_ABYSS_PURPLE
		holder.add_child(edge_p)
		var edge_w := Line2D.new()
		edge_w.name = "WhiteEdge"
		edge_w.points = closed
		edge_w.width = 3.0
		edge_w.default_color = COLOR_PAPER
		holder.add_child(edge_w)
		_pg2_p4_shards.append(holder)

	# P5：中央破框大格 (260, 72, 760×576)＋格内幕冠背景层＋放射集中线＋格上裂颅透明前景出格
	_pg2_p5_root = Control.new()
	_pg2_p5_root.name = "P5MobBreakout"
	_pg2_p5_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pg2_p5_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p5_root.visible = false
	_page2.add_child(_pg2_p5_root)

	_pg2_p5_frame = Panel.new()
	_pg2_p5_frame.name = "P5Frame"
	_pg2_p5_frame.position = P5_FRAME_RECT.position
	_pg2_p5_frame.size = P5_FRAME_RECT.size
	_pg2_p5_frame.clip_contents = true
	_pg2_p5_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p5_frame.add_theme_stylebox_override("panel", _panel_box(COLOR_INK, COLOR_PAPER, 6))
	_pg2_p5_root.add_child(_pg2_p5_frame)

	_pg2_p5_inner = Control.new()
	_pg2_p5_inner.name = "P5InnerClip"
	_pg2_p5_inner.position = Vector2(6, 6)
	_pg2_p5_inner.size = Vector2(P5_FRAME_RECT.size.x - 12.0, P5_FRAME_RECT.size.y - 12.0)
	_pg2_p5_inner.clip_contents = true
	_pg2_p5_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p5_frame.add_child(_pg2_p5_inner)

	# D317 P5 幕冠背景层：位于集中线之下、裂颅之下，基准框 (614, 26, 400×400) 裁进格内区，45% 亮度＋11 眼原亮度＋独立镰臂举起
	_pg2_p5_muguan_wrap = Control.new()
	_pg2_p5_muguan_wrap.name = "P5MuGuanBgLayer"
	_pg2_p5_muguan_wrap.position = P5_MUGUAN_STAGE_RECT.position - (P5_FRAME_RECT.position + Vector2(6, 6))
	_pg2_p5_muguan_wrap.size = P5_MUGUAN_STAGE_RECT.size
	_pg2_p5_muguan_wrap.pivot_offset = P5_MUGUAN_STAGE_RECT.size * 0.5
	_pg2_p5_muguan_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p5_inner.add_child(_pg2_p5_muguan_wrap)

	var p5_ratio := P5_MUGUAN_STAGE_RECT.size / Vector2(768.0, 768.0)
	_pg2_p5_muguan_body = Polygon2D.new()
	_pg2_p5_muguan_body.name = "P5MuGuanBody"
	var body_pts := PackedVector2Array()
	for pt in MUGUAN_BODY_POLY_768:
		body_pts.append(Vector2(pt.x * p5_ratio.x, pt.y * p5_ratio.y))
	_pg2_p5_muguan_body.polygon = body_pts
	_pg2_p5_muguan_body.color = Color(0.46, 0.36, 0.58, 0.94)
	_pg2_p5_muguan_wrap.add_child(_pg2_p5_muguan_body)

	# 幕冠右镰式骨臂独立支点（绕右肩关节缓缓向上举起，在裂颅扑近后镰尖仍自右上缘探出）
	_p5_muguan_scythe_base_pos = Vector2(P5_MUGUAN_SCYTHE_PIVOT_768.x * p5_ratio.x, P5_MUGUAN_SCYTHE_PIVOT_768.y * p5_ratio.y)
	_pg2_p5_muguan_scythe_pivot = Node2D.new()
	_pg2_p5_muguan_scythe_pivot.name = "P5MuGuanScythePivot"
	_pg2_p5_muguan_scythe_pivot.position = _p5_muguan_scythe_base_pos
	_pg2_p5_muguan_scythe_pivot.rotation_degrees = P5_MUGUAN_SCYTHE_START_DEG
	_pg2_p5_muguan_wrap.add_child(_pg2_p5_muguan_scythe_pivot)

	_pg2_p5_muguan_scythe_poly = Polygon2D.new()
	_pg2_p5_muguan_scythe_poly.name = "P5MuGuanScytheArm"
	var scythe_pts := PackedVector2Array()
	for pt in MUGUAN_SCYTHE_POLY_768:
		scythe_pts.append(Vector2(pt.x * p5_ratio.x, pt.y * p5_ratio.y) - _p5_muguan_scythe_base_pos)
	_pg2_p5_muguan_scythe_poly.polygon = scythe_pts
	_pg2_p5_muguan_scythe_poly.color = Color(0.66, 0.56, 0.80, 0.96)
	_pg2_p5_muguan_scythe_pivot.add_child(_pg2_p5_muguan_scythe_poly)

	for i in MUGUAN_EYE_RECTS_768.size():
		var er: Rect2 = MUGUAN_EYE_RECTS_768[i]
		var eye_tr := TextureRect.new()
		eye_tr.name = "P5MuGuanEye_%d" % i
		eye_tr.position = Vector2(er.position.x * p5_ratio.x, er.position.y * p5_ratio.y)
		eye_tr.size = Vector2(er.size.x * p5_ratio.x, er.size.y * p5_ratio.y)
		eye_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		eye_tr.stretch_mode = TextureRect.STRETCH_SCALE
		eye_tr.material = eye_add_mat
		eye_tr.modulate = Color(1.0, 1.0, 1.0, 1.0)
		eye_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pg2_p5_muguan_wrap.add_child(eye_tr)
		_pg2_p5_muguan_eyes.append(eye_tr)

	# 放射黑白＋暗紫集中线（置于幕冠之上、裂颅之下；右上幕冠视窗方向退远并柔化，保幕冠 11 眼与举镰剪影清晰可读）
	_pg2_p5_rays = Control.new()
	_pg2_p5_rays.name = "FocusLines"
	_pg2_p5_rays.position = Vector2(374, 282)
	_pg2_p5_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p5_inner.add_child(_pg2_p5_rays)
	for k in range(44):
		var ang := float(k) * TAU / 44.0
		var in_muguan_quad := (ang > 4.55 or ang < 0.15)
		var r0 := (288.0 if in_muguan_quad else 196.0) + float(k % 4) * 26.0
		var r1 := 520.0
		var perp := Vector2(-sin(ang), cos(ang))
		var half_w := 4.8 if k % 3 == 0 else 2.4
		var ray := Polygon2D.new()
		ray.polygon = PackedVector2Array([
			Vector2(cos(ang), sin(ang)) * r0,
			Vector2(cos(ang), sin(ang)) * r1 + perp * half_w,
			Vector2(cos(ang), sin(ang)) * r1 - perp * half_w,
		])
		var rc := COLOR_ABYSS_PURPLE if (k % 3 == 0) else (COLOR_PAPER if k % 2 == 0 else COLOR_GRAY_DARK)
		ray.color = Color(rc.r, rc.g, rc.b, 0.32 if in_muguan_quad else 0.78)
		_pg2_p5_rays.add_child(ray)

	# 裂颅透明前景（置于 _pg2_p5_frame 之外的同级上层，真正破框出格）
	_pg2_p5_mob = TextureRect.new()
	_pg2_p5_mob.name = "R2aOutOfFrame"
	_pg2_p5_mob.position = Vector2(272, -8)
	_pg2_p5_mob.size = Vector2(736, 736)
	_pg2_p5_mob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pg2_p5_mob.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pg2_p5_mob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg2_p5_root.add_child(_pg2_p5_mob)


func _build_mid_page3() -> void:
	_page3 = Control.new()
	_page3.name = "Page3_BlackFlameCage"
	_page3.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page3.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page3.visible = false
	_mid_stage.add_child(_page3)

	# P6：顶部右上锐利斜切窄格 (340, 36, 880×220) ＋ 冲出格框左下角的漆黑冰蓝魔炎舌
	var p6 := _make_comic_panel(_page3, "Pg3P6BlackFlame", Rect2(340, 36, 880, 220))
	_pg3_p6_frame = p6.frame
	_pg3_p6_img = p6.img
	_pg3_p6_speed = Control.new()
	_pg3_p6_speed.name = "P6DiagonalSpeed"
	_pg3_p6_speed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pg3_p6_speed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(p6.inner as Control).add_child(_pg3_p6_speed)
	for k in range(8):
		var ln := Line2D.new()
		var x0 := 180.0 + float(k) * 90.0
		ln.points = PackedVector2Array([Vector2(x0 + 130.0, -10.0), Vector2(x0 - 40.0, 220.0)])
		ln.width = 2.4 if k % 2 == 0 else 1.5
		ln.default_color = Color(COLOR_ICE_BLUE.r, COLOR_ICE_BLUE.g, COLOR_ICE_BLUE.b, 0.36)
		_pg3_p6_speed.add_child(ln)

	_pg3_p6_flame_out = Polygon2D.new()
	_pg3_p6_flame_out.name = "P6IceFlameOut"
	_pg3_p6_flame_out.polygon = PackedVector2Array([
		Vector2(738, 214), Vector2(656, 256), Vector2(586, 286), Vector2(636, 272), Vector2(704, 248), Vector2(768, 224),
	])
	_pg3_p6_flame_out.color = COLOR_ICE_BLUE
	_page3.add_child(_pg3_p6_flame_out)

	_pg3_p6_flame_core = Polygon2D.new()
	_pg3_p6_flame_core.name = "P6BlackFlameCore"
	_pg3_p6_flame_core.polygon = PackedVector2Array([
		Vector2(746, 218), Vector2(664, 256), Vector2(614, 278), Vector2(692, 246), Vector2(758, 224),
	])
	_pg3_p6_flame_core.color = COLOR_INK
	_page3.add_child(_pg3_p6_flame_core)

	# P7：中部收窄眼部横条格 (370, 276, 540×120) ＋ 首 2 帧黑白反色闪材质（bw_mode=1.0，零补色偏色）
	var p7 := _make_comic_panel(_page3, "Pg3P7Eyes", Rect2(370, 276, 540, 120), COLOR_PURPLE_BRIGHT)
	_pg3_p7_frame = p7.frame
	_pg3_p7_img = p7.img
	_pg3_p7_mat = ShaderMaterial.new()
	_pg3_p7_mat.shader = _get_invert_shader()
	_pg3_p7_mat.set_shader_parameter("invert_amount", 0.0)
	_pg3_p7_mat.set_shader_parameter("bw_mode", 1.0)
	_pg3_p7_img.material = _pg3_p7_mat
	_pg3_p7_frame.visible = false

	# P8：中下部黑炎狱落地对峙格 (96, 412, 860×276) ＋ 冰蓝跃动焰光边
	var p8 := _make_comic_panel(_page3, "Pg3P8FlameCage", Rect2(96, 412, 860, 276))
	_pg3_p8_frame = p8.frame
	_pg3_p8_img = p8.img
	_pg3_p8_frame.visible = false
	_pg3_p8_flame_rim = Line2D.new()
	_pg3_p8_flame_rim.name = "P8FlameRim"
	_pg3_p8_flame_rim.points = PackedVector2Array([
		Vector2(500, 684), Vector2(580, 668), Vector2(672, 684), Vector2(780, 664), Vector2(952, 684),
	])
	_pg3_p8_flame_rim.width = 4.0
	_pg3_p8_flame_rim.default_color = COLOR_ICE_BLUE
	_pg3_p8_flame_rim.visible = false
	_page3.add_child(_pg3_p8_flame_rim)


func _build_mid_page4() -> void:
	_page4 = Control.new()
	_page4.name = "Page4_PredatorClash"
	_page4.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page4.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page4.visible = false
	_mid_stage.add_child(_page4)

	# P8a：左上捕食者初现拦爪格 (48, 44, 780×340)
	var p8a := _make_comic_panel(_page4, "Pg4P8aPredator", Rect2(48, 44, 780, 340))
	_pg4_p8a_frame = p8a.frame
	_pg4_p8a_img = p8a.img

	# P8b：右下压盖黑槽 + 捕食噬臂格 (440, 344, 792×340) + 向左侧掌心吸入速度线
	_pg4_p8b_gutter = ColorRect.new()
	_pg4_p8b_gutter.name = "Pg4P8bGutter"
	_pg4_p8b_gutter.position = Vector2(430, 334)
	_pg4_p8b_gutter.size = Vector2(812, 360)
	_pg4_p8b_gutter.color = COLOR_INK
	_pg4_p8b_gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg4_p8b_gutter.visible = false
	_page4.add_child(_pg4_p8b_gutter)

	var p8b := _make_comic_panel(_page4, "Pg4P8bDevourArm", Rect2(440, 344, 792, 340))
	_pg4_p8b_frame = p8b.frame
	_pg4_p8b_img = p8b.img
	_pg4_p8b_frame.visible = false

	_pg4_p8b_suction = Control.new()
	_pg4_p8b_suction.name = "P8bSuctionLines"
	_pg4_p8b_suction.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pg4_p8b_suction.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg4_p8b_suction.visible = false
	_pg4_p8b_frame.add_child(_pg4_p8b_suction)
	for k in range(10):
		var ln := Line2D.new()
		var y0 := 34.0 + float(k) * 29.0
		ln.points = PackedVector2Array([Vector2(780.0, y0 + 14.0), Vector2(310.0 + float(k % 3) * 40.0, y0 - 6.0)])
		ln.width = 2.4 if k % 2 == 0 else 1.5
		ln.default_color = Color(COLOR_ICE_BLUE.r, COLOR_ICE_BLUE.g, COLOR_ICE_BLUE.b, 0.36) if k % 2 == 0 else Color(COLOR_PAPER.r, COLOR_PAPER.g, COLOR_PAPER.b, 0.30)
		_pg4_p8b_suction.add_child(ln)


func _build_mid_page5() -> void:
	_page5 = Control.new()
	_page5.name = "Page5_BeelzebubCast"
	_page5.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page5.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page5.visible = false
	_mid_stage.add_child(_page5)

	# P9 全片核心大格 (60, 94, 1160×532)：4 张递进静图 + 实时暴食黑蓝旋涡 + 唯一金瞳锐芒
	var p9 := _make_comic_panel(_page5, "Pg5P9Beelzebub", Rect2(60, 94, 1160, 532))
	_pg5_p9_frame = p9.frame
	_pg5_p9_img_a = p9.img
	var inner: Control = p9.inner
	_pg5_p9_img_b = TextureRect.new()
	_pg5_p9_img_b.name = "ImgB"
	_pg5_p9_img_b.size = inner.size
	_pg5_p9_img_b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pg5_p9_img_b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_pg5_p9_img_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg5_p9_img_b.modulate.a = 0.0
	inner.add_child(_pg5_p9_img_b)

	# 实时掌心暴食黑蓝旋转光环（细锐加法弧线，对齐 R5a 右掌心 ~(768, 396)，烘托手绘黑涡而不遮挡线稿）
	_pg5_vortex_root = Control.new()
	_pg5_vortex_root.name = "P9VortexRings"
	_pg5_vortex_root.position = Vector2(768.0, 396.0)
	_pg5_vortex_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_pg5_vortex_root)
	var vortex_add := CanvasItemMaterial.new()
	vortex_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var ring_specs := [
		[118.0, 125.0, COLOR_ICE_BLUE],
		[88.0, 95.0, COLOR_ABYSS_PURPLE],
		[56.0, 62.0, COLOR_ICE_GLOW],
	]
	for i in ring_specs.size():
		var rs: Array = ring_specs[i]
		var poly := Polygon2D.new()
		poly.name = "VortexRing_%d" % i
		poly.polygon = _ring_arc_poly(float(rs[0]), float(rs[1]), 22, 0.62)
		poly.color = rs[2]
		poly.material = vortex_add
		_pg5_vortex_root.add_child(poly)
		_pg5_vortex_rings.append(poly)

	# A1 唯一金瞳十字星芒（精确对齐 R5a 裁切后右金瞳中心 ~(292, 48)）
	_pg5_gold_root = Control.new()
	_pg5_gold_root.name = "P9GoldEyeGlint"
	_pg5_gold_root.position = Vector2(292.0, 48.0)
	_pg5_gold_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg5_gold_root.visible = false
	inner.add_child(_pg5_gold_root)

	_pg5_gold_glow = TextureRect.new()
	_pg5_gold_glow.name = "GoldGlow"
	_pg5_gold_glow.texture = _get_glint_glow_tex()
	_pg5_gold_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pg5_gold_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_pg5_gold_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg5_gold_root.add_child(_pg5_gold_glow)

	_pg5_gold_star = Polygon2D.new()
	_pg5_gold_star.name = "GoldStar"
	_pg5_gold_star.polygon = PackedVector2Array([
		Vector2(0, -48), Vector2(3, -5),
		Vector2(16, -15), Vector2(5, -3),
		Vector2(76, 0), Vector2(5, 3),
		Vector2(16, 15), Vector2(3, 5),
		Vector2(0, 48), Vector2(-3, 5),
		Vector2(-16, 15), Vector2(-5, 3),
		Vector2(-76, 0), Vector2(-5, -3),
		Vector2(-16, -15), Vector2(-3, -5),
	])
	_pg5_gold_star.color = Color(COLOR_GOLD_EYE.r, COLOR_GOLD_EYE.g, COLOR_GOLD_EYE.b, 0.0)
	_pg5_gold_root.add_child(_pg5_gold_star)


func _build_mid_page6() -> void:
	_page6 = Control.new()
	_page6.name = "Page6_DevourBoth"
	_page6.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page6.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page6.visible = false
	_mid_stage.add_child(_page6)

	# P9a：左上暴食双怪吞噬格 (48, 40, 760×348) —— 1:1 对齐 rift4_mid_end.webp
	var p9a := _make_comic_panel(_page6, "Pg6P9aSwallow", Rect2(48, 40, 760, 348))
	_pg6_p9a_frame = p9a.frame
	_pg6_p9a_img = p9a.img
	_pg6_p9a_mat = ShaderMaterial.new()
	_pg6_p9a_mat.shader = _get_invert_shader()
	_pg6_p9a_mat.set_shader_parameter("invert_amount", 0.0)
	_pg6_p9a_img.material = _pg6_p9a_mat

	_pg6_p9a_flow = Control.new()
	_pg6_p9a_flow.name = "P9aSuctionFlow"
	_pg6_p9a_flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pg6_p9a_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(p9a.inner as Control).add_child(_pg6_p9a_flow)
	for k in range(10):
		var ln := Line2D.new()
		var y0 := 28.0 + float(k) * 32.0
		ln.points = PackedVector2Array([Vector2(745.0, y0), Vector2(180.0, 175.0 + (y0 - 175.0) * 0.25)])
		ln.width = 2.2 if k % 2 == 0 else 1.4
		ln.default_color = Color(COLOR_ICE_BLUE.r, COLOR_ICE_BLUE.g, COLOR_ICE_BLUE.b, 0.34)
		_pg6_p9a_flow.add_child(ln)

	# P9a 奇点引力吸弯格框覆层（位于 P9a 之上、P9b 黑槽之下）
	_pg6_p9a_warp = Node2D.new()
	_pg6_p9a_warp.name = "Pg6P9aBentFrame"
	_pg6_p9a_warp.visible = false
	_page6.add_child(_pg6_p9a_warp)
	for s_i in range(4):
		var mk := Polygon2D.new()
		mk.name = "P9aMask_%d" % s_i
		mk.color = COLOR_INK
		_pg6_p9a_warp.add_child(mk)
		_pg6_p9a_warp_masks.append(mk)
	_pg6_p9a_warp_glow = Line2D.new()
	_pg6_p9a_warp_glow.name = "P9aBendGlow"
	_pg6_p9a_warp_glow.width = 7.5
	_pg6_p9a_warp_glow.default_color = Color(COLOR_ICE_BLUE.r, COLOR_ICE_BLUE.g, COLOR_ICE_BLUE.b, 0.45)
	_pg6_p9a_warp_glow.closed = true
	_pg6_p9a_warp.add_child(_pg6_p9a_warp_glow)
	_pg6_p9a_warp_border = Line2D.new()
	_pg6_p9a_warp_border.name = "P9aBendBorder"
	_pg6_p9a_warp_border.width = 5.0
	_pg6_p9a_warp_border.default_color = COLOR_PAPER
	_pg6_p9a_warp_border.closed = true
	_pg6_p9a_warp.add_child(_pg6_p9a_warp_border)

	# P9b：右下压盖黑槽 (330, 316, 912×378) + 奇点收束吸框格 (340, 326, 892×358)
	_pg6_p9b_gutter = ColorRect.new()
	_pg6_p9b_gutter.name = "Pg6P9bGutter"
	_pg6_p9b_gutter.position = Vector2(330, 316)
	_pg6_p9b_gutter.size = Vector2(912, 378)
	_pg6_p9b_gutter.color = COLOR_INK
	_pg6_p9b_gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg6_p9b_gutter.visible = false
	_page6.add_child(_pg6_p9b_gutter)

	var p9b := _make_comic_panel(_page6, "Pg6P9bSingularity", Rect2(340, 326, 892, 358))
	_pg6_p9b_frame = p9b.frame
	_pg6_p9b_img = p9b.img
	_pg6_p9b_frame.visible = false

	# P9b 奇点引力吸弯格框覆层（四边真实向 SINGULARITY_CENTER (702,512) 凹弯收拢，末 0.15s 锁帧移交 P10）
	_pg6_p9b_warp = Node2D.new()
	_pg6_p9b_warp.name = "Pg6P9bBentFrame"
	_pg6_p9b_warp.visible = false
	_page6.add_child(_pg6_p9b_warp)
	for s_i in range(4):
		var mk := Polygon2D.new()
		mk.name = "P9bMask_%d" % s_i
		mk.color = COLOR_INK
		_pg6_p9b_warp.add_child(mk)
		_pg6_p9b_warp_masks.append(mk)
	_pg6_p9b_warp_glow = Line2D.new()
	_pg6_p9b_warp_glow.name = "P9bBendGlow"
	_pg6_p9b_warp_glow.width = 8.5
	_pg6_p9b_warp_glow.default_color = Color(COLOR_ICE_BLUE.r, COLOR_ICE_BLUE.g, COLOR_ICE_BLUE.b, 0.55)
	_pg6_p9b_warp_glow.closed = true
	_pg6_p9b_warp.add_child(_pg6_p9b_warp_glow)
	_pg6_p9b_warp_border = Line2D.new()
	_pg6_p9b_warp_border.name = "P9bBendBorder"
	_pg6_p9b_warp_border.width = 5.0
	_pg6_p9b_warp_border.default_color = COLOR_PAPER
	_pg6_p9b_warp_border.closed = true
	_pg6_p9b_warp.add_child(_pg6_p9b_warp_border)

	# 奇点向心吸力流线（精准汇聚到 R10 指尖奇点 SINGULARITY_CENTER (702, 512)，末 0.15s 收净对齐 rift4_mid_end.webp）
	_pg6_p9b_pull = Control.new()
	_pg6_p9b_pull.name = "P9bSingularityPull"
	_pg6_p9b_pull.position = SINGULARITY_CENTER
	_pg6_p9b_pull.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pg6_p9b_pull.visible = false
	_page6.add_child(_pg6_p9b_pull)
	for k in range(12):
		var ang := float(k) * TAU / 12.0
		var ln := Line2D.new()
		ln.points = PackedVector2Array([Vector2(cos(ang), sin(ang)) * 310.0, Vector2(cos(ang + 0.18), sin(ang + 0.18)) * 42.0])
		ln.width = 3.0 if k % 2 == 0 else 2.0
		ln.default_color = COLOR_ICE_BLUE if k % 2 == 0 else COLOR_ABYSS_PURPLE
		_pg6_p9b_pull.add_child(ln)


## 按奇点引力实时拉弯第 6 页 P9a／P9b 白色漫画格框（四边真实向 SINGULARITY_CENTER 凹弯并遮罩原直边）
func _sync_page6_bent_frames(bend_u: float, p9b_slide: Vector2) -> void:
	var active := bend_u > 0.01
	var p9a_sb := _pg6_p9a_frame.get_theme_stylebox("panel") as StyleBoxFlat
	var p9b_sb := _pg6_p9b_frame.get_theme_stylebox("panel") as StyleBoxFlat
	if p9a_sb != null:
		p9a_sb.set_border_width_all(0 if active else 5)
	if p9b_sb != null:
		p9b_sb.set_border_width_all(0 if active else 5)
	if _pg6_p9a_warp != null:
		_pg6_p9a_warp.visible = active
	if _pg6_p9b_warp != null:
		_pg6_p9b_warp.visible = active
	if not active:
		return
	var p9a_rect := Rect2(48.0, 40.0, 760.0, 348.0)
	var p9b_rect := Rect2(Vector2(340.0, 326.0) + p9b_slide, Vector2(892.0, 358.0))
	_update_bent_panel_overlay(p9a_rect, SINGULARITY_CENTER, bend_u, false, _pg6_p9a_warp_masks, _pg6_p9a_warp_glow, _pg6_p9a_warp_border)
	_update_bent_panel_overlay(p9b_rect, SINGULARITY_CENTER + p9b_slide, bend_u, true, _pg6_p9b_warp_masks, _pg6_p9b_warp_glow, _pg6_p9b_warp_border)


func _update_bent_panel_overlay(rect: Rect2, center: Vector2, bend_u: float, center_inside: bool, masks: Array[Polygon2D], glow: Line2D, border: Line2D) -> void:
	var segs := 12
	var pad := 6.0
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var edge_defs := [
		[Vector2(x0, y0), Vector2(x1, y0), Vector2(0.0, 1.0), Vector2(x0 - pad, y0 - pad), Vector2(x1 + pad, y0 - pad)],
		[Vector2(x1, y0), Vector2(x1, y1), Vector2(-1.0, 0.0), Vector2(x1 + pad, y0 - pad), Vector2(x1 + pad, y1 + pad)],
		[Vector2(x1, y1), Vector2(x0, y1), Vector2(0.0, -1.0), Vector2(x1 + pad, y1 + pad), Vector2(x0 - pad, y1 + pad)],
		[Vector2(x0, y1), Vector2(x0, y0), Vector2(1.0, 0.0), Vector2(x0 - pad, y1 + pad), Vector2(x0 - pad, y0 - pad)],
	]
	var contour := PackedVector2Array()
	for side_idx in range(4):
		var ed: Array = edge_defs[side_idx]
		var pa: Vector2 = ed[0]
		var pb: Vector2 = ed[1]
		var inward: Vector2 = ed[2]
		var out_a: Vector2 = ed[3]
		var out_b: Vector2 = ed[4]
		var curve_pts := PackedVector2Array()
		for k in range(segs + 1):
			var u := float(k) / float(segs)
			var p := pa.lerp(pb, u)
			var to_c := center - p
			var dist := maxf(to_c.length(), 1.0)
			var bent := p
			if center_inside:
				var pull := clampf(5200.0 / dist, 8.0, 34.0) * bend_u
				bent = p + (to_c / dist) * pull
			else:
				# 奇点位于 P9a 右下方：四边沿各自内法线按距奇点反比向内凹弯，绝不露出直边空隙
				var align := maxf((to_c / dist).dot(inward), 0.18)
				var pull := clampf(4200.0 / dist, 5.0, 24.0) * align * bend_u
				bent = p + inward * pull
			curve_pts.append(bent)
			if k < segs:
				contour.append(bent)
		var mask_pts := PackedVector2Array([out_a, out_b])
		for k in range(segs, -1, -1):
			mask_pts.append(curve_pts[k])
		if side_idx < masks.size():
			masks[side_idx].polygon = mask_pts
	if glow != null:
		glow.points = contour
		glow.default_color = Color(COLOR_ICE_BLUE.r, COLOR_ICE_BLUE.g, COLOR_ICE_BLUE.b, 0.55 * bend_u)
	if border != null:
		border.points = contour


func _bind_p4_shard_textures(tex: Texture2D) -> void:
	if tex == null:
		return
	var ts := tex.get_size()
	for holder in _pg2_p4_shards:
		var poly := holder.get_node_or_null("ShardPoly") as Polygon2D
		if poly != null:
			poly.texture = tex
			poly.uv = _covered_uvs(poly.polygon, STAGE_SIZE, ts, 1.0)


func _set_zoom_rect(tr: TextureRect, base_size: Vector2, zoom: float, offset := Vector2.ZERO) -> void:
	var z := maxf(zoom, 1.0)
	var cur := base_size * z
	tr.size = cur
	tr.position = (base_size - cur) * 0.5 + offset


func _set_frame_border_color(frame: Panel, col: Color) -> void:
	var sb := frame.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = col


func _build_phase_p10() -> void:
	# 重要：PhaseP10 严禁放任何全屏不透明底板，确保 8 块径向残页向心吞碎后实时露出底层真实 Map004
	_p10_layer = Control.new()
	_p10_layer.name = "PhaseP10"
	_p10_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_p10_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p10_layer.visible = false
	_stage_layer.add_child(_p10_layer)

	# 纹理承载节点（隐藏，实际渲染走下方 8 块径向坍缩残页 Polygon2D）
	_p10_end_rect = TextureRect.new()
	_p10_end_rect.name = "P9bEndTex"
	_p10_end_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_p10_end_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_p10_end_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_p10_end_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p10_end_rect.visible = false
	_p10_layer.add_child(_p10_end_rect)

	# 8 块径向锯齿残页容器（将 1280×720 第 6 页沿中心奇点撕成 8 块，向心旋转吸入坍缩）
	_p10_wedges_root = Control.new()
	_p10_wedges_root.name = "DevourWedgesRoot"
	_p10_wedges_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_p10_wedges_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p10_layer.add_child(_p10_wedges_root)

	_p10_wedge_mat = ShaderMaterial.new()
	_p10_wedge_mat.shader = _get_invert_shader()
	_p10_wedge_mat.set_shader_parameter("invert_amount", 0.0)

	# 按顺时针将 1280×720 边界切分为 8 块不规则径向扇区（以 SINGULARITY_CENTER (702,512) 为奇点，零跳位无缝覆盖全屏）
	var c := P10_SINGULARITY
	var rim_pts: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(702.0, 0.0),
		Vector2(1280.0, 0.0),
		Vector2(1280.0, 480.0),
		Vector2(1280.0, 720.0),
		Vector2(702.0, 720.0),
		Vector2(0.0, 720.0),
		Vector2(0.0, 480.0),
	]
	var spoke_mids: Array[Vector2] = []
	for i in P10_SHARD_WEDGE_COUNT:
		var a := rim_pts[i]
		var dir := (a - c).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var jag := 14.0 if i % 2 == 0 else -14.0
		var mid := c.lerp(a, 0.50) + perp * jag
		mid.x = clampf(mid.x, 4.0, STAGE_SIZE.x - 4.0)
		mid.y = clampf(mid.y, 4.0, STAGE_SIZE.y - 4.0)
		spoke_mids.append(mid)
	for i in P10_SHARD_WEDGE_COUNT:
		var a := rim_pts[i]
		var b := rim_pts[(i + 1) % P10_SHARD_WEDGE_COUNT]
		var mid_a := spoke_mids[i]
		var mid_b := spoke_mids[(i + 1) % P10_SHARD_WEDGE_COUNT]
		var global_pts := PackedVector2Array([c, mid_a, a, b, mid_b])
		var local_pts := PackedVector2Array()
		for gp in global_pts:
			local_pts.append(gp - c)

		var holder := Node2D.new()
		holder.name = "DevourWedge_%d" % i
		holder.position = c
		_p10_wedges_root.add_child(holder)

		var poly := Polygon2D.new()
		poly.name = "WedgePoly"
		poly.polygon = local_pts
		poly.material = _p10_wedge_mat
		holder.add_child(poly)

		var edge := Line2D.new()
		edge.name = "WedgeTearEdge"
		edge.points = PackedVector2Array([Vector2.ZERO, mid_a - c, a - c])
		edge.width = 4.0
		edge.default_color = COLOR_ICE_BLUE if i % 2 == 0 else COLOR_PAPER
		holder.add_child(edge)

		var out_dir := ((a + b) * 0.5 - c).normalized()
		_p10_wedges.append(holder)
		_p10_wedge_polys.append(poly)
		_p10_wedge_dirs.append(out_dir)
		_p10_wedge_spins.append((0.72 + float(i % 3) * 0.16) * (-1.0 if i % 2 == 0 else 1.0))
		_p10_wedge_delays.append(float(i % 4) * 0.035)

	# 漆黑冰蓝暴食坍缩环（锐利薄环＋加法光晕，衬托 R6 利姆露收势剪影）
	_p10_vortex_root = Control.new()
	_p10_vortex_root.name = "BeelzebubCollapseRing"
	_p10_vortex_root.position = P10_SINGULARITY
	_p10_vortex_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p10_layer.add_child(_p10_vortex_root)

	var p10_add := CanvasItemMaterial.new()
	p10_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_p10_vortex_outer = Polygon2D.new()
	_p10_vortex_outer.name = "VortexOuterIce"
	_p10_vortex_outer.polygon = _ring_arc_poly(212.0, 228.0, 32, 0.86)
	_p10_vortex_outer.color = COLOR_ICE_BLUE
	_p10_vortex_outer.material = p10_add
	_p10_vortex_root.add_child(_p10_vortex_outer)

	_p10_vortex_mid = Polygon2D.new()
	_p10_vortex_mid.name = "VortexMidPurple"
	_p10_vortex_mid.polygon = _ring_arc_poly(158.0, 178.0, 28, 0.82)
	_p10_vortex_mid.color = COLOR_ABYSS_PURPLE
	_p10_vortex_mid.material = p10_add
	_p10_vortex_root.add_child(_p10_vortex_mid)

	_p10_vortex_core = Polygon2D.new()
	_p10_vortex_core.name = "VortexBlackCore"
	_p10_vortex_core.polygon = _soft_cloud_poly(Vector2.ZERO, Vector2(88.0, 84.0), 0.0, 7)
	_p10_vortex_core.color = Color(COLOR_INK.r, COLOR_INK.g, COLOR_INK.b, 0.88)
	_p10_vortex_root.add_child(_p10_vortex_core)

	# 碎页粒子（96 片，连同 P11d 20 片共 116 <= 120）
	_p10_shards = CPUParticles2D.new()
	_p10_shards.name = "P10DevourParticles"
	_p10_shards.position = P10_SINGULARITY
	_p10_shards.emitting = false
	_p10_shards.one_shot = true
	_p10_shards.explosiveness = 0.84
	_p10_shards.amount = P10_SHARD_AMOUNT
	_p10_shards.lifetime = 1.35
	_p10_shards.texture = _get_shard_particle_tex()
	_p10_shards.emission_shape = CPUParticles2D.EMISSION_SHAPE_RING
	_p10_shards.emission_ring_radius = 290.0
	_p10_shards.emission_ring_inner_radius = 70.0
	_p10_shards.direction = Vector2(0.0, -0.2)
	_p10_shards.spread = 180.0
	_p10_shards.gravity = Vector2(0.0, 120.0)
	_p10_shards.radial_accel_min = -420.0
	_p10_shards.radial_accel_max = -180.0
	_p10_shards.tangential_accel_min = 120.0
	_p10_shards.tangential_accel_max = 260.0
	_p10_shards.initial_velocity_min = 90.0
	_p10_shards.initial_velocity_max = 260.0
	_p10_shards.angular_velocity_min = -360.0
	_p10_shards.angular_velocity_max = 360.0
	_p10_shards.scale_amount_min = 0.60
	_p10_shards.scale_amount_max = 1.50
	_p10_shards.color_ramp = _shard_color_ramp()
	_p10_layer.add_child(_p10_shards)

	# R6 暴食收势透明前景（基准 768×768，STRETCH_KEEP_ASPECT_CENTERED）
	_p10_settle_rect = TextureRect.new()
	_p10_settle_rect.name = "R6SettleTex"
	_p10_settle_rect.position = (STAGE_SIZE - Vector2(768.0, 768.0)) * 0.5
	_p10_settle_rect.size = Vector2(768.0, 768.0)
	_p10_settle_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_p10_settle_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_p10_settle_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p10_settle_rect.visible = false
	_p10_layer.add_child(_p10_settle_rect)


func _build_phase_p11(_font: Font) -> void:
	_p11_layer = Control.new()
	_p11_layer.name = "PhaseP11"
	_p11_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_p11_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p11_layer.visible = false
	_stage_layer.add_child(_p11_layer)

	_p11_dim = ColorRect.new()
	_p11_dim.name = "LobbyDim"
	_p11_dim.color = Color(0.043, 0.043, 0.055, 0.20)
	_p11_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_p11_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p11_layer.add_child(_p11_dim)

	# 左侧斜切破边漫画微笑立绘残格 (44, 132, 480×440)
	_p11_portrait_box = Panel.new()
	_p11_portrait_box.name = "PortraitShard"
	_p11_portrait_box.position = Vector2(44, 132)
	_p11_portrait_box.size = Vector2(480, 440)
	_p11_portrait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p11_portrait_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_p11_layer.add_child(_p11_portrait_box)

	var shadow_pts := PackedVector2Array()
	for p in P11_SHARD_OUTER:
		shadow_pts.append(p + Vector2(10.0, 12.0))
	var shadow_poly := Polygon2D.new()
	shadow_poly.name = "ShardShadow"
	shadow_poly.polygon = shadow_pts
	shadow_poly.color = Color(COLOR_INK.r, COLOR_INK.g, COLOR_INK.b, 0.56)
	_p11_portrait_box.add_child(shadow_poly)

	var outer_poly := Polygon2D.new()
	outer_poly.name = "ShardWhiteFrame"
	outer_poly.polygon = PackedVector2Array(P11_SHARD_OUTER)
	outer_poly.color = COLOR_PAPER
	_p11_portrait_box.add_child(outer_poly)

	var bg_poly := Polygon2D.new()
	bg_poly.name = "ShardInkBg"
	bg_poly.polygon = PackedVector2Array(P11_SHARD_INNER)
	bg_poly.color = COLOR_INK
	_p11_portrait_box.add_child(bg_poly)

	_p11_portrait_poly = Polygon2D.new()
	_p11_portrait_poly.name = "R5cPortraitShard"
	_p11_portrait_poly.polygon = PackedVector2Array(P11_SHARD_INNER)
	_p11_portrait_box.add_child(_p11_portrait_poly)

	# 利姆露专属冰蓝竖条点睛（替代三阶朱红条）
	var ice_bar := Polygon2D.new()
	ice_bar.name = "IceBlueAccent"
	ice_bar.polygon = PackedVector2Array([Vector2(18, 18), Vector2(26, 18), Vector2(27, 418), Vector2(19, 418)])
	ice_bar.color = COLOR_ICE_BLUE
	_p11_portrait_box.add_child(ice_bar)

	var closed_inner := PackedVector2Array(P11_SHARD_INNER)
	closed_inner.append(P11_SHARD_INNER[0])
	_p11_border_line = Line2D.new()
	_p11_border_line.name = "ShardInkEdge"
	_p11_border_line.points = closed_inner
	_p11_border_line.width = 3.0
	_p11_border_line.default_color = COLOR_INK
	_p11_portrait_box.add_child(_p11_border_line)

	# P11b 25.7s 专用单拍紫蓝电纹框边（仅沿右侧破边亮 0.26s，绝不染正文）
	_p11_flash_edge = Line2D.new()
	_p11_flash_edge.name = "ShardFlashEdge"
	_p11_flash_edge.points = PackedVector2Array([
		Vector2(465, 5),
		Vector2(450, 126),
		Vector2(471, 160),
		Vector2(456, 284),
		Vector2(475, 327),
		Vector2(461, 432),
	])
	_p11_flash_edge.width = 4.0
	_p11_flash_edge.default_color = COLOR_ICE_BLUE
	_p11_flash_edge.visible = false
	_p11_portrait_box.add_child(_p11_flash_edge)

	# P11c 朝正下方南门方向轻飘的青蓝＋黑炎微尘（轻量 Polygon2D，不占粒子预算）
	for i in range(8):
		var mote := Polygon2D.new()
		mote.name = "SouthMote_%d" % i
		var r := 5.5 if i % 2 == 0 else 4.0
		mote.polygon = PackedVector2Array([Vector2(0, -r), Vector2(r * 0.75, 0), Vector2(0, r * 1.2), Vector2(-r * 0.75, 0)])
		mote.color = COLOR_ICE_BLUE if i % 3 != 0 else COLOR_ABYSS_PURPLE
		mote.visible = false
		_p11_portrait_box.add_child(mote)
		_p11_south_motes.append(mote)

	_p11_portrait_rect = TextureRect.new()
	_p11_portrait_rect.name = "R5cPortraitTex"
	_p11_portrait_rect.position = Vector2(18, 14)
	_p11_portrait_rect.size = Vector2(442, 412)
	_p11_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_p11_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_p11_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p11_portrait_rect.visible = false
	_p11_portrait_box.add_child(_p11_portrait_rect)

	# P11d 末段残格碎纸粒子（20 片，连同 P10 96 片共 116 <= 120）
	_p11_shards = CPUParticles2D.new()
	_p11_shards.name = "P11ShardParticles"
	_p11_shards.position = Vector2(280.0, 350.0)
	_p11_shards.emitting = false
	_p11_shards.one_shot = true
	_p11_shards.explosiveness = 0.85
	_p11_shards.amount = P11_SHARD_AMOUNT
	_p11_shards.lifetime = 1.10
	_p11_shards.texture = _get_shard_particle_tex()
	_p11_shards.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_p11_shards.emission_rect_extents = Vector2(220.0, 190.0)
	_p11_shards.direction = Vector2(0.42, 0.78)
	_p11_shards.spread = 54.0
	_p11_shards.gravity = Vector2(20.0, 65.0)
	_p11_shards.initial_velocity_min = 120.0
	_p11_shards.initial_velocity_max = 310.0
	_p11_shards.angular_velocity_min = -240.0
	_p11_shards.angular_velocity_max = 240.0
	_p11_shards.scale_amount_min = 0.55
	_p11_shards.scale_amount_max = 1.25
	_p11_shards.color_ramp = _shard_color_ramp()
	_p11_layer.add_child(_p11_shards)


func _build_sfx_layer(font: Font) -> void:
	_sfx_layer = Control.new()
	_sfx_layer.name = "SfxLayer"
	_sfx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sfx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_sfx_layer)

	var sharp_font: Font = font
	if font != null:
		var fv := FontVariation.new()
		fv.base_font = font
		fv.variation_transform = Transform2D(Vector2(0.90, 0.0), Vector2(-0.18, 1.05), Vector2.ZERO)
		fv.spacing_glyph = 2
		sharp_font = fv

	for cue in SFX_CUES:
		var lbl := Label.new()
		lbl.name = "Sfx_" + str(cue.id)
		lbl.text = str(cue.text)
		lbl.position = cue.pos
		lbl.rotation_degrees = float(cue.rot_deg)
		lbl.visible = false
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", sharp_font if bool(cue.get("sharp", false)) else font)
		lbl.add_theme_font_size_override("font_size", int(cue.size))
		lbl.add_theme_color_override("font_color", cue.color)
		lbl.add_theme_color_override("font_outline_color", cue.outline)
		var is_devour := str(cue.kind) == "devour"
		lbl.add_theme_constant_override("outline_size", 16 if is_devour else 8)
		if is_devour:
			lbl.add_theme_color_override("font_shadow_color", COLOR_ICE_BLUE)
			lbl.add_theme_constant_override("shadow_offset_x", 6)
			lbl.add_theme_constant_override("shadow_offset_y", 6)
		elif bool(cue.get("ice_shadow", false)):
			lbl.add_theme_color_override("font_shadow_color", COLOR_ICE_BLUE)
			lbl.add_theme_constant_override("shadow_offset_x", 4)
			lbl.add_theme_constant_override("shadow_offset_y", 4)
		elif bool(cue.get("purple_shadow", false)):
			lbl.add_theme_color_override("font_shadow_color", COLOR_ABYSS_PURPLE)
			lbl.add_theme_constant_override("shadow_offset_x", 5)
			lbl.add_theme_constant_override("shadow_offset_y", 5)
		elif bool(cue.get("sharp", false)):
			lbl.add_theme_color_override("font_shadow_color", COLOR_INK)
			lbl.add_theme_constant_override("shadow_offset_x", 4)
			lbl.add_theme_constant_override("shadow_offset_y", 3)
		_sfx_layer.add_child(lbl)
		_sfx_labels[str(cue.id)] = lbl


func _build_dialogue_layer(font: Font) -> void:
	_dialogue_layer = Control.new()
	_dialogue_layer.name = "DialogueLayer"
	_dialogue_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialogue_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dialogue_layer)

	# 1) P1 下沿黑底细白边（2px）漫画旁白框（whisper，无名签，单行居中）
	_narration_p1_box = PanelContainer.new()
	_narration_p1_box.name = "NarrationP1"
	_narration_p1_box.position = Vector2(48, 524)
	_narration_p1_box.size = Vector2(560, 76)
	_narration_p1_box.visible = false
	_narration_p1_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p1_sb := _panel_box(COLOR_INK, COLOR_PAPER, 2)
	p1_sb.set_content_margin_all(14)
	_narration_p1_box.add_theme_stylebox_override("panel", p1_sb)
	_dialogue_layer.add_child(_narration_p1_box)

	_narration_p1_label = Label.new()
	_narration_p1_label.name = "Text"
	_narration_p1_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_narration_p1_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_narration_p1_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_narration_p1_label.add_theme_font_override("font", font)
	_narration_p1_label.add_theme_font_size_override("font_size", 26)
	_narration_p1_label.add_theme_color_override("font_color", COLOR_PAPER)
	_narration_p1_box.add_child(_narration_p1_label)

	# 2) P11a~c 右侧白底黑粗框尖尾气泡 (556, 200, 676×280) ＋ 左上外缘常驻冰蓝竖条名签
	# D325 定稿：26px 字号＋显式语义断行，气泡箱高扩至 224px 宽松容下 3 行 stay 零裁切
	_speech_group = Control.new()
	_speech_group.name = "SpeechGroup"
	_speech_group.position = Vector2(556, 200)
	_speech_group.size = Vector2(676, 280)
	_speech_group.visible = false
	_speech_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_layer.add_child(_speech_group)

	_speech_bubble_wrap = Control.new()
	_speech_bubble_wrap.name = "SpeechBubbleWrap"
	_speech_bubble_wrap.position = Vector2(0, 0)
	_speech_bubble_wrap.size = Vector2(676, 280)
	_speech_bubble_wrap.pivot_offset = Vector2(338, 140)
	_speech_bubble_wrap.visible = false
	_speech_bubble_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speech_group.add_child(_speech_bubble_wrap)

	_speech_bubble_box = PanelContainer.new()
	_speech_bubble_box.name = "SpeechBubble"
	_speech_bubble_box.position = Vector2(12, 28)
	_speech_bubble_box.size = Vector2(664, 224)
	_speech_bubble_box.visible = false
	_speech_bubble_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb_bubble := _panel_box(COLOR_PAPER, COLOR_INK, 5)
	sb_bubble.set_corner_radius_all(6)
	sb_bubble.shadow_color = Color(COLOR_INK.r, COLOR_INK.g, COLOR_INK.b, 0.36)
	sb_bubble.shadow_size = 6
	sb_bubble.shadow_offset = Vector2(6, 7)
	sb_bubble.content_margin_left = 24
	sb_bubble.content_margin_right = 20
	sb_bubble.content_margin_top = 26
	sb_bubble.content_margin_bottom = 20
	_speech_bubble_box.add_theme_stylebox_override("panel", sb_bubble)
	_speech_bubble_wrap.add_child(_speech_bubble_box)

	_speech_tail_white = Polygon2D.new()
	_speech_tail_white.name = "SpeechTailFill"
	_speech_tail_white.polygon = PackedVector2Array([
		Vector2(-26, 126),
		Vector2(20, 102),
		Vector2(20, 146),
	])
	_speech_tail_white.color = COLOR_PAPER
	_speech_bubble_wrap.add_child(_speech_tail_white)

	_speech_tail_outline = Line2D.new()
	_speech_tail_outline.name = "SpeechTailOutline"
	_speech_tail_outline.points = PackedVector2Array([
		Vector2(16, 103),
		Vector2(-26, 126),
		Vector2(16, 145),
	])
	_speech_tail_outline.width = 5.0
	_speech_tail_outline.joint_mode = Line2D.LINE_JOINT_SHARP
	_speech_tail_outline.default_color = COLOR_INK
	_speech_bubble_wrap.add_child(_speech_tail_outline)

	# P11b 25.7s 气泡外框右下角单拍紫蓝细角（严格在框外，联动 224px 新高度，绝不染正文）
	_speech_flash_corner = Line2D.new()
	_speech_flash_corner.name = "BubbleFlashCorner"
	_speech_flash_corner.points = PackedVector2Array([
		Vector2(628, 252),
		Vector2(676, 252),
		Vector2(676, 204),
	])
	_speech_flash_corner.width = 4.0
	_speech_flash_corner.default_color = COLOR_ICE_BLUE
	_speech_flash_corner.visible = false
	_speech_bubble_wrap.add_child(_speech_flash_corner)

	_speech_text_label = Label.new()
	_speech_text_label.name = "Text"
	_speech_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech_text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speech_text_label.custom_minimum_size = Vector2(616, 160)
	_speech_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speech_text_label.add_theme_font_override("font", font)
	_speech_text_label.add_theme_font_size_override("font_size", 26)
	_speech_text_label.add_theme_color_override("font_color", COLOR_INK)
	_speech_text_label.add_theme_constant_override("outline_size", 0)
	_speech_text_label.add_theme_constant_override("line_spacing", 10)
	_speech_bubble_box.add_child(_speech_text_label)

	_speech_nameplate = PanelContainer.new()
	_speech_nameplate.name = "SpeechNameplate"
	_speech_nameplate.position = Vector2(30, 2)
	_speech_nameplate.size = Vector2(148, 42)
	_speech_nameplate.visible = false
	_speech_nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var np_sb := _panel_box(COLOR_INK, COLOR_INK, 2)
	np_sb.content_margin_left = 10
	np_sb.content_margin_right = 14
	np_sb.content_margin_top = 4
	np_sb.content_margin_bottom = 4
	_speech_nameplate.add_theme_stylebox_override("panel", np_sb)
	_speech_group.add_child(_speech_nameplate)

	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_theme_constant_override("separation", 8)
	_speech_nameplate.add_child(name_row)

	var ice_bar := ColorRect.new()
	ice_bar.name = "SpeakerBar"
	ice_bar.color = COLOR_ICE_BLUE
	ice_bar.custom_minimum_size = Vector2(6, 26)
	ice_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(ice_bar)

	_speech_speaker_label = Label.new()
	_speech_speaker_label.name = "Speaker"
	_speech_speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speech_speaker_label.add_theme_font_override("font", font)
	_speech_speaker_label.add_theme_font_size_override("font_size", 22)
	_speech_speaker_label.add_theme_color_override("font_color", COLOR_PAPER)
	name_row.add_child(_speech_speaker_label)

	# 3) P11d 底部居中半透明墨黑底浅银白字（#DCDCE0）收尾旁白条（after）
	_narration_end_box = PanelContainer.new()
	_narration_end_box.name = "NarrationEnd"
	_narration_end_box.position = Vector2(300, 612)
	_narration_end_box.size = Vector2(680, 64)
	_narration_end_box.visible = false
	_narration_end_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var end_sb := _panel_box(Color(0.043, 0.043, 0.055, 0.86), Color(0, 0, 0, 0), 0)
	end_sb.set_content_margin_all(14)
	_narration_end_box.add_theme_stylebox_override("panel", end_sb)
	_dialogue_layer.add_child(_narration_end_box)

	_narration_end_label = Label.new()
	_narration_end_label.name = "Text"
	_narration_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_narration_end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_narration_end_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_narration_end_label.add_theme_font_override("font", font)
	_narration_end_label.add_theme_font_size_override("font_size", 24)
	_narration_end_label.add_theme_color_override("font_color", COLOR_AFTER_TEXT)
	_narration_end_box.add_child(_narration_end_label)


func _sync_p10_textures() -> void:
	var end_tex: Texture2D = _p10_end_rect.texture if (_p10_end_rect != null and _p10_end_rect.texture != null) else _get_mid_end_fallback_tex()
	if end_tex != null:
		var ts := end_tex.get_size()
		for i in _p10_wedge_polys.size():
			var poly: Polygon2D = _p10_wedge_polys[i]
			var global_pts := PackedVector2Array()
			for lp in poly.polygon:
				global_pts.append(lp + P10_SINGULARITY)
			poly.texture = end_tex
			poly.uv = _covered_uvs(global_pts, STAGE_SIZE, ts, 1.0)
	if _p10_settle_rect != null and _p10_settle_rect.texture == null:
		_p10_settle_rect.texture = _get_r6_fallback_tex()


func _sync_p11_portrait_texture(zoom: float) -> void:
	if _p11_portrait_poly == null:
		return
	var tex: Texture2D = _p11_portrait_rect.texture if (_p11_portrait_rect != null and _p11_portrait_rect.texture != null) else _get_r5c_fallback_tex()
	if tex != null:
		_p11_portrait_poly.texture = tex
		_p11_portrait_poly.uv = _covered_uvs(_p11_portrait_poly.polygon, Vector2(480.0, 440.0), tex.get_size(), zoom)


static func _covered_uvs(pts: PackedVector2Array, box_size: Vector2, tex_size: Vector2, zoom := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0 or box_size.x <= 0.0 or box_size.y <= 0.0:
		return pts
	var scale_factor := maxf(box_size.x / tex_size.x, box_size.y / tex_size.y) * maxf(zoom, 1.0)
	var shown := box_size / scale_factor
	var origin := (tex_size - shown) * 0.5
	for p in pts:
		var norm := Vector2(p.x / box_size.x, p.y / box_size.y)
		out.append(origin + norm * shown)
	return out


static func _ring_arc_poly(r_in: float, r_out: float, steps := 24, coverage := 0.85) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var span := TAU * clampf(coverage, 0.1, 0.99)
	for i in range(steps + 1):
		var ang := float(i) * span / float(steps)
		var jitter := 1.0 + 0.06 * sin(ang * 5.0)
		pts.append(Vector2(cos(ang), sin(ang)) * (r_out * jitter))
	for i in range(steps, -1, -1):
		var ang := float(i) * span / float(steps)
		pts.append(Vector2(cos(ang), sin(ang)) * r_in)
	return pts


static func _soft_cloud_poly(center: Vector2, radii: Vector2, rot: float, seed_idx: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var steps := 16
	for k in range(steps):
		var ang := float(k) * TAU / float(steps)
		var lobe := 0.84 + 0.16 * sin(ang * 3.0 + float(seed_idx) * 1.4) + 0.08 * cos(ang * 5.0 - float(seed_idx))
		var local := Vector2(cos(ang) * radii.x * lobe, sin(ang) * radii.y * lobe).rotated(rot)
		pts.append(center + local)
	return pts


static func _ease_out_back_subtle(u: float) -> float:
	var t := clampf(u, 0.0, 1.0)
	var c1 := 1.15
	var c3 := c1 + 1.0
	var x := t - 1.0
	return 1.0 + c3 * x * x * x + c1 * x * x


static func _panel_box(bg: Color, border: Color, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	return sb


static func _shard_color_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.76, 0.92, 0.98, 0.92),
		Color(0.30, 0.79, 0.94, 0.0),
	])
	return g


## 反色冲击帧轻量着色器（兼容 gl_compatibility；bw_mode=1.0 时走纯黑白灰度反色，避免紫瞳泛绿补色）
static func _get_invert_shader() -> Shader:
	if _invert_shader == null:
		_invert_shader = Shader.new()
		_invert_shader.code = """shader_type canvas_item;
uniform float invert_amount : hint_range(0.0, 1.0) = 0.0;
uniform float bw_mode : hint_range(0.0, 1.0) = 0.0;
varying vec4 v_mod;
void vertex() {
	v_mod = COLOR;
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 inv_rgb = vec3(1.0) - c.rgb;
	vec3 inv_bw = vec3(1.0 - lum);
	vec3 inv = mix(inv_rgb, inv_bw, bw_mode);
	COLOR = vec4(mix(c.rgb, inv, invert_amount) * v_mod.rgb, c.a * v_mod.a);
}
"""
	return _invert_shader


## P4 裂隙窗软边羽化遮罩（中央全透明，四周柔滑过渡至深渊墨黑 #0B0B0E）
static func _get_feather_mask_tex() -> Texture2D:
	if _cached_feather_tex != null:
		return _cached_feather_tex
	var w := 128
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var vy := minf(float(y) / 10.0, float(h - 1 - y) / 10.0)
		for x in range(w):
			var vx := minf(float(x) / 16.0, float(w - 1 - x) / 16.0)
			var clear := clampf(minf(vx, vy), 0.0, 1.0)
			var edge_a := pow(1.0 - clear, 1.8)
			img.set_pixel(x, y, Color(COLOR_INK.r, COLOR_INK.g, COLOR_INK.b, edge_a))
	_cached_feather_tex = ImageTexture.create_from_image(img)
	return _cached_feather_tex


## P9 金瞳柔和径向光晕贴图（64×64）
static func _get_glint_glow_tex() -> Texture2D:
	if _cached_glint_glow_tex != null:
		return _cached_glint_glow_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half).length() / half
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.6)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_cached_glint_glow_tex = ImageTexture.create_from_image(img)
	return _cached_glint_glow_tex


## 黑白网点＋冰蓝碎纸粒子纹理（28×22，供 P10 与 P11d 共享）
static func _get_shard_particle_tex() -> Texture2D:
	if _cached_shard_tex != null:
		return _cached_shard_tex
	var w := 28
	var h := 22
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		var x0 := int(round(lerpf(4.0, 1.0, float(y) / float(h))))
		var x1 := int(round(lerpf(25.0, 20.0, float(y) / float(h))))
		for x in range(x0, x1):
			var on_edge := (y <= 1 or y >= h - 2 or x <= x0 + 1 or x >= x1 - 2)
			if on_edge:
				img.set_pixel(x, y, COLOR_INK)
			elif ((x + y) % 4 == 0 and (x - y) % 4 == 0):
				img.set_pixel(x, y, COLOR_ICE_BLUE)
			else:
				img.set_pixel(x, y, COLOR_PAPER)
	_cached_shard_tex = ImageTexture.create_from_image(img)
	return _cached_shard_tex


## P1 无视口传入时的程序占位方桌大厅底图
static func _get_p1_fallback_tex() -> Texture2D:
	if _cached_p1_fallback_tex != null:
		return _cached_p1_fallback_tex
	var w := 320
	var h := 180
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.64, 0.62, 0.60, 1.0))
	for x in range(0, w, 24):
		img.fill_rect(Rect2i(x, 0, 2, h), Color(0.32, 0.31, 0.34, 1.0))
	for y in range(0, h, 24):
		img.fill_rect(Rect2i(0, y, w, 2), Color(0.32, 0.31, 0.34, 1.0))
	img.fill_rect(Rect2i(110, 56, 100, 68), Color(0.36, 0.28, 0.24, 1.0))
	img.fill_rect(Rect2i(116, 62, 88, 56), Color(0.72, 0.62, 0.50, 1.0))
	var center := Vector2(160.0, 88.0)
	for y in range(58, 118):
		for x in range(130, 190):
			var d := Vector2(x, y).distance_to(center)
			if d < 26.0:
				var a := atan2(float(y) - center.y, float(x) - center.x)
				var spiral := sin(d * 0.45 + a * 3.0)
				img.set_pixel(x, y, COLOR_ICE_BLUE if spiral > 0.55 else (COLOR_PURPLE_BRIGHT if spiral > 0.1 else COLOR_ABYSS_PURPLE))
	_cached_p1_fallback_tex = ImageTexture.create_from_image(img)
	return _cached_p1_fallback_tex


## P10 尾帧缺图时的程序占位画页
static func _get_mid_end_fallback_tex() -> Texture2D:
	if _cached_mid_end_fallback_tex != null:
		return _cached_mid_end_fallback_tex
	var w := 320
	var h := 180
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(COLOR_INK)
	img.fill_rect(Rect2i(12, 10, 190, 87), COLOR_PAPER)
	img.fill_rect(Rect2i(14, 12, 186, 83), COLOR_ABYSS_DARK)
	img.fill_rect(Rect2i(85, 81, 223, 90), COLOR_PAPER)
	img.fill_rect(Rect2i(87, 83, 219, 86), Color(0.08, 0.08, 0.12, 1.0))
	var c := Vector2(SINGULARITY_CENTER.x / STAGE_SIZE.x * float(w), SINGULARITY_CENTER.y / STAGE_SIZE.y * float(h))
	for y in range(60, 120):
		for x in range(130, 190):
			var d := Vector2(x, y).distance_to(c)
			if d < 26.0 and d > 16.0:
				img.set_pixel(x, y, COLOR_ICE_BLUE)
			elif d <= 16.0:
				img.set_pixel(x, y, COLOR_INK)
	_cached_mid_end_fallback_tex = ImageTexture.create_from_image(img)
	return _cached_mid_end_fallback_tex


## R6 收势前景缺图时的程序占位
static func _get_r6_fallback_tex() -> Texture2D:
	if _cached_r6_fallback_tex != null:
		return _cached_r6_fallback_tex
	var sz := 192
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(96.0, 96.0)
	for y in range(24, 168):
		for x in range(24, 168):
			var d := Vector2(x, y).distance_to(c)
			if d > 58.0 and d < 66.0:
				img.set_pixel(x, y, COLOR_ICE_BLUE)
			elif d <= 38.0:
				img.set_pixel(x, y, COLOR_INK)
	_cached_r6_fallback_tex = ImageTexture.create_from_image(img)
	return _cached_r6_fallback_tex


## R5c 微笑立绘缺图时的程序占位
static func _get_r5c_fallback_tex() -> Texture2D:
	if _cached_r5c_fallback_tex != null:
		return _cached_r5c_fallback_tex
	var w := 240
	var h := 220
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(COLOR_INK)
	img.fill_rect(Rect2i(50, 120, 110, 96), Color(0.14, 0.17, 0.24, 1.0))
	img.fill_rect(Rect2i(78, 36, 56, 72), COLOR_PAPER)
	img.fill_rect(Rect2i(184, 166, 36, 22), COLOR_ICE_BLUE)
	_cached_r5c_fallback_tex = ImageTexture.create_from_image(img)
	return _cached_r5c_fallback_tex
