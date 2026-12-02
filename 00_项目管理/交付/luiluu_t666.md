# 交付：luiluu/t666

- 车道／工作者：小A · T666 芙空咩咩子大招演出跟「显示技能动画」开关走
- 状态：可合并
- 公共规矩 v1.8＋附则 A
- 基线：`main` `4d3864c48`（含 `github/main` `8d672dc08`，dev.1007，已含 T656）

## 变更记录草稿

## 2026-12-02 【小A·T666·未经审查】天启篇芙空与咩咩子大招演出跟「显示技能动画」开关走（dev.待定）

- 玩家可见：天启篇中芙空与咩咩子的四个大招全屏演出改为跟随设置「显示技能动画」（默认关）：关闭时不播放全屏封面与 4 段特效演出、技能效果与伤害照常结算；开启时照旧完整播放；原版西游存档零改动，大招数值系数未动。
- 依据 Kyo 12-02 事项 93（e3577）与 T656 核查 P3-2：
  - **开关判断接线**：在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/tianqi_fukong_ult_fx.gd:236-251` 的 `XTianqiFukongUltFx.ult_action` 中，照宿傩演出（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_scene.gd:443`）的写法增加 `if not XConfig.flag("CombatSkillAnimation"): return false` 判断；`should_mount` 仍仅看 `ENABLED` 与 `XTianqi.active`，保证天启篇战斗中切换开关即时生效且西游档零挂载。
  - **专项测试补齐**：在 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_fukong_ult_fx.gd` 中沿用 `XConfig.path_override` 隔离临时配置文件，新增以下断言并适配默认关口径：
    - `config.skill_anim_default_off`：校验临时干净配置下 `CombatSkillAnimation` 默认为 `false`；
    - `xiyou.ult_action_false`：显式打开 `CombatSkillAnimation` 后校验西游档依然绝不触发；
    - `e2e.skill_anim_off_ult_action_false` 与 `e2e.skill_anim_off_skips_fx_and_resolves`：开关关时 `ult_action` 为假，走真实 `XBattleLogic.execute` + `XBattleScene._play` 验证不播全屏演出（`played_history` 为空、两节点隐藏）且技能照常结算（命中记录非空、敌方扣血）；
    - `e2e.skill_anim_on_ult_action_true` 与 `e2e.skill_anim_on_plays_fx_and_resolves`：开关开时 `ult_action` 为真，走真实 `XBattleLogic.execute` + `XBattleScene._play` 验证照旧完整播完封面＋4 段特效并正常结算；
    - `switch.skill_anim_off_no_action` 与 `switch.skill_anim_on_allows`：纯逻辑层开／关各一条专项断言。
  - **边界守住**：只管天启篇，未动原版西游逻辑，未碰芙空／咩咩子任何数值系数（避免与并行 T662 冲突）。
- 验证：
  - 本机单跑专项（`--headless --audio-driver Dummy`）：`tests/xiyou_tianqi_fukong_ult_fx.tscn` 76/76 通过。
  - 发行空壳：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` 退出码 0（99 个脚本，998 个函数都有）。
  - 云端选测（`fukong_ult_art` 组，5 个场景 1 片）：提交 `79762683af`（分支 `luiluu/t666`）全部通过，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46838940467 ：
    - `xiyou_tianqi_fukong_ult_fx.tscn` 76/76
    - `xiyou_tianqi_fukong_k1.tscn` 63/63
    - `xiyou_tianqi_fukong_k2.tscn` 63/63
    - `xiyou_tianqi_fukong_k3.tscn` 83/83
    - `xiyou_gojo.tscn` 96/96
  - 截图：本单仅加开关判断与专项断言，无新增截图。
- 提交：`79762683a`

## 交接板

- 下一步：可安排核查后由总装合并 `luiluu/t666`。
- 用户试玩说明：天启篇中芙空与咩咩子的四个大招全屏演出改为跟随设置里的「显示技能动画」（默认关）：关时不播全屏演出、技能伤害与效果照常结算；打开设置后照旧播完整封面与 4 段手绘特效。
- 需要用户决定：无。

## 进度账

- T666 芙空咩咩子大招演出跟「显示技能动画」开关走：0% → 100%，`ult_action` 接入 `XConfig.flag("CombatSkillAnimation")` 判断，专项测试补齐开关默认关与开／关端到端断言（76/76），发行空壳、交付自检与云端 `fukong_ult_art` 组 5/5 场景全部通过。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiFukongUltFx.ult_action` | 14 处调用方、含定义共 15 处（`git grep -nE '[^[:alnum:]_]ult_action[[:space:]]*\(' -- '*.gd'`） | 调用方 14 处逐处结论：`modes/xiyou/battle/battle_scene.gd:2670`（序列路径）与 `battle_scene.gd:2716`（普通 action 路径）2 处生产调用均按预期在 `CombatSkillAnimation` 关时跳过 `_fukong_ult_fx` 且不阻断后续 `XSequencePlayer`/伤害结算，开时照旧触发；`tests/xiyou_tianqi_fukong_ult_fx.gd` 12 处测试调用（`L171/306/325/347/349/378/476/478/482/485/489/491`）均已显式设定 `CombatSkillAnimation` 状态并全部通过（76/76），无其他调用方受影响 |

## 本分支提交

- `79762683a` T666：芙空／咩咩子大招演出 ult_action 跟 CombatSkillAnimation 开关走并补开关开／关专项断言
