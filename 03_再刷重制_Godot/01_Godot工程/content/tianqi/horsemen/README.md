# 天启篇四骑士战斗美术

已接入 Kyo 确认定稿的四骑士战斗图与拆件（T818）。源文件在本机 `03_再刷重制_Godot/02_内容与素材/新美术/Tianqi*_v1/`（Git 排除，原稿不进仓库），这里只放游戏真正读的成品图。重出：`python3 03_再刷重制_Godot/03_转换工具/天启四骑士美术导出.py`（然后跑一次 `godot --import`）。

接入代码：`modes/xiyou/core/tianqi_horsemen_art.gd`（`XTianqiHorsemenArt`），回退开关 `XTianqiHorsemenArt.ENABLED = false`。西游档零改动，资源位于 `content/tianqi/*`（发行构建 DENY 排除）。

| 文件 | 美术编号与版本 | 尺寸 | 处理与拆件 | 用途 |
| --- | --- | --- | --- | --- |
| `Tianqi_Horsemen_War.png` | T11 战争骑士·莉co 战斗站姿 v3（粉紫洛丽塔定稿，`TianqiWar_v1/source/T11_war_knight_battle_v3_1024.png`） | 512×472 透明 | 绿底抠图＋去色溢，裁至基线 y944，预乘 Lanczos ×0.5；`appearances.json` 配 `scale: 0.5`（逻辑 256×236） | 战争骑士·莉co 战斗图 |
| `Tianqi_Horsemen_Famine.png` | T10 饥荒骑士·小镇做题家三阶悟道 v4 定稿（`TianqiFamine_v1/source/T10_famine_stage3_boss_v4_1024.png`） | 512×472 透明 | 品红底抠图＋去色溢＋连通域分离本体，裁至基线 y944，×0.5；`appearances.json` 配 `scale: 0.5, hideShadow: true` | 饥荒骑士本体（1～2 阶待定稿前暂复用本体） |
| `Tianqi_Horsemen_Famine_sword.png` | 同上（拆件：右侧倒悬铜钱剑） | 512×472 透明 | 同画布原位分层拆件（同七首之龙格式） | 36 层三阶悟道浮现并独立悬浮 |
| `Tianqi_Horsemen_Famine_dagger.png` | 同上（拆件：左上铜钱匕） | 512×472 透明 | 同画布原位分层拆件 | 36 层三阶悟道浮现并独立悬浮 |
| `Tianqi_Horsemen_Famine_book.png` | 同上（拆件：左侧展开金书） | 512×472 透明 | 同画布原位分层拆件 | 36 层三阶悟道浮现并独立悬浮 |
| `Tianqi_Horsemen_Plague_shield.png` | T16 瘟疫骑士·混子「盾之真身」独立特效层 v1（概念 v2 已确认，`TianqiPlague_v1/source/T16_plague_shield_vfx_v1_1024.png`） | 512×512 透明 | 预乘 Lanczos ×0.5 | 36 层混子 2 阶起开盾（`shield_open` 且未碎盾）叠在身前，碎盾后隐藏 |

- **尚未定稿、暂未接入**：死亡骑士·勇者战斗站姿（T9 v1 待看稿）、瘟疫骑士·混子常态战斗站姿（T12 v2 待看稿）、饥荒一阶／二阶战斗站姿（T10 一二阶待看稿）、混子小弟 A／B／C（无图），定稿后补入导出脚本与本目录即可无缝替换。
