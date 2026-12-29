# 天启篇四骑士战斗美术

已接入 Kyo 定稿的四骑士 18 动作像素战斗图集（T967，替代 T818 单张过渡图；口径见 D441～D444、D543、D550）。源文件在私密设计仓 `重制设定/角色美术重制/四骑士/`（只读，原稿不进游戏仓），这里只放游戏真正读的成品图。重出：`python3 03_再刷重制_Godot/03_转换工具/天启四骑士美术导出.py`（然后跑一次 `godot --headless --audio-driver Dummy --import`）。

接入代码：`modes/xiyou/core/tianqi_horsemen_art.gd`（`XTianqiHorsemenArt`）与 `modes/xiyou/appearances.json`，回退开关 `XTianqiHorsemenArt.ENABLED = false`。西游档零改动，资源位于 `content/tianqi/*`（发行构建 DENY 排除）。

| 文件 | 来源与规格 | 尺寸 | 处理与显示口径 | 用途 |
| --- | --- | --- | --- | --- |
| `Tianqi_Horsemen_Death.png` | 死亡骑士·勇者 18 动作像素图集（`勇者动作/勇者_18动作图集.png`） | 1728×1152（9×6，192×192/格） | 朝右、脚底 y=191、最近邻 1:1 像素（对比我方 128 格为 1.5 倍） | 死亡骑士本体／影子／生存战／证道 |
| `Tianqi_Horsemen_War.png` | 战争骑士·莉co 18 动作像素图集（`莉co动作/莉co_18动作图集.png`） | 1728×1152（9×6，192×192/格） | 同上 | 战争骑士本体／影子／生存战／证道 |
| `Tianqi_Horsemen_Famine.png` | 饥荒骑士·小镇做题家身体层（`做题家动作/做题家_18动作身体层.png`） | 1728×1152（9×6，192×192/格） | 同上；一二阶新站姿定稿后通过 `FAMINE_STAGE_BATTLERS` 替换 | 饥荒骑士本体／影子／生存战／证道 |
| `Tianqi_Horsemen_Famine_treasures.png` | 饥荒骑士·小镇做题家独立法宝层（`做题家动作/做题家_18动作法宝层.png`） | 1728×1152（9×6，192×192/格） | 垫在身体层后（`show_behind_parent=true`），同格同步切帧，仅 36 层三阶悟道显出 | 饥荒骑士三阶悟道三法宝同步动效层 |
| `Tianqi_Horsemen_Plague.png` | 瘟疫骑士·混子 18 动作像素图集（`混子动作/混子_18动作图集.png`） | 1728×1152（9×6，192×192/格） | 同上 | 瘟疫骑士本体／影子／生存战／证道 |
| `Tianqi_Horsemen_Plague_shield.png` | 瘟疫骑士·混子「盾之真身」独立特效层（T16 v1） | 512×512 透明 | 预乘 Lanczos ×0.5；按新 192 格小人尺寸重调偏移缩放、不挡脸 | 36 层混子 2 阶起开盾叠在身前，碎盾隐、恢复嘲讽重现 |

- **尚未接入、继续占位**：混子小弟 A／B／C（仍借 `horsemen.json` 占位壳）；做题家一二阶独立站姿图集定稿后在 `XTianqiHorsemenArt.FAMINE_STAGE_BATTLERS` 填名切换。
