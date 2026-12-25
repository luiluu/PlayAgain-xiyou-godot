# 芙空与咩咩子专属头像（T934）

Kyo 2026-12-25 定稿（D531）：芙空用 A、咩咩子用 B。两张图原样拷入，未改画面。

| 文件 | 角色 | 原图来源（私密设计仓） | 规格 |
| --- | --- | --- | --- |
| `TianqiFukong_Face.png` | 181 芙空 | `重制设定/角色美术重制/芙空咩咩子_头像/芙空_A.png` | 144×144 透明 RGBA PNG（单格，faceIndex=0） |
| `TianqiMiemiezi_Face.png` | 182 咩咩子 | `重制设定/角色美术重制/芙空咩咩子_头像/咩咩子_B.png` | 144×144 透明 RGBA PNG（单格，faceIndex=0） |

- 接入代码：`modes/xiyou/core/tianqi_fukong.gd`（`XTianqiFukong.FACE_NAMES`、`face_path`、`actor_rec`、`actor_rec_for`）、`modes/xiyou/core/xdb.gd`（`XDB.img_path("faces", ...)`）。
- 隔离：位于 `content/tianqi/`，当前西游发行包由 `export_presets.cfg` 与 `发行内容审计.py`（`DENY`）排除；验收包及未来启封发行包凭随仓提交的 `.png.import` 正常读取。
- 兜底：若关闭开关（`XTianqiFukong.FACE_ART = false`）或贴图缺失，`face_path` 返回空串，界面显示空圆／空框兜底，不退回里德的脸。
