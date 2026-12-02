# 天启篇 · 芙空与咩咩子大招演出素材（T656）

只用于天启篇战斗演出（位于 `content/tianqi/`，发行包已由 `export_presets.cfg` 与 `发行内容审计.py` 排除）。

## 一、可替换大招封面（1280×720 PNG）

四个大招封面走独立固定资源位，后续如需换图只需直接覆盖对应文件，无需改代码：

| 文件名 | 对应技能（ID） | 定稿来源（私密设计仓） |
| --- | --- | --- |
| `cover_red_comet.png` | 芙空 · 奥义·赤红彗星（`11511`） | `T652_r5_奥义·赤红彗星_封面.png`（提交 `761012af`） |
| `cover_comet_finale.png` | 芙空 · 奥义·彗星终焉（`11523`） | `T652_r7_奥义·彗星终焉_封面.png`（提交 `253540e8`） |
| `cover_ruiner_dive.png` | 咩咩子 · 破棘灭尽旋·天（`11534`） | `T652_r7_破棘灭尽旋·天_封面.png`（提交 `253540e8`） |
| `cover_king_dive.png` | 咩咩子 · 破棘灭尽旋·极（`11543`） | `T652_r7_破棘灭尽旋·极_封面.png`（提交 `253540e8`） |

## 二、四招 4 段手绘战斗特效层（1280×720 RGBA PNG）

从私密仓 T652 r5（提交 `761012af`）与 r6（提交 `0f1901af`）定稿战斗内特效关键帧剥离 `DemonCastle1` 样稿底图、样例精灵与样稿标注框后得到的独立透明特效层，适配任意战斗背景，播放层级为「战斗背景之上、角色与界面之下」（参考五条悟无量空处），一次性播完退场、不做常驻领域：

- **奥义·赤红彗星（`11511`）**：`fx_red_comet_01.png`（逆喷升空）、`fx_red_comet_02.png`（彗星陡降）、`fx_red_comet_03.png`（音爆命中）、`fx_red_comet_04.png`（焦土滞空）
- **奥义·彗星终焉（`11523`）**：`fx_comet_finale_01.png`（脉动跃迁）、`fx_comet_finale_02.png`（空间星坠）、`fx_comet_finale_03.png`（侵蚀五连爆）、`fx_comet_finale_04.png`（终焉清蚀）
- **破棘灭尽旋·天（`11534`）**：`fx_ruiner_dive_01.png`（拔高俯冲）、`fx_ruiner_dive_02.png`（破棘旋砸）、`fx_ruiner_dive_03.png`（五根黑刺）、`fx_ruiner_dive_04.png`（残刺软化）
- **破棘灭尽旋·极（`11543`）**：`fx_king_dive_01.png`（棘王跃空）、`fx_king_dive_02.png`（金刚旋砸）、`fx_king_dive_03.png`（五棘引爆裂伤）、`fx_king_dive_04.png`（回血留棘）
