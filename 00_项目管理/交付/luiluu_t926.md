# 交付：luiluu/t926

- 车道／工作者：T926 敌人头顶角标避让（小A，gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-25 【小A·T926·未经审查】启封敌人头顶角标避让名牌、血条与脸并缓存布局（dev.待定）

- 玩家可见：启封篇战斗中，前排敌人头顶的状态角标不再盖住后排敌人的名牌、血条和脸部；多角标拥挤时自动挪到自身身边空位或收窄换行显示，仍清晰可读；西游档战斗画面不变。
- 公用角标组件一处修复（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/tianqi_weak_badges.gd`），不给单个状态打补丁，也不改 `battle_scene.gd` 等西游路径：
  - 统一测量场上所有活着可见敌人的名牌矩形（含新皮肤菱形、胶囊底与状态图标）、血条矩形及贴图可见像素上半身脸区，并纳入视口安全区（兼容 1280×720 与手机 1600×720 宽屏）、行动顺序条、首领信息区与左上按钮避让。
  - 按视觉直觉与归属明确度依次尝试自身头顶正中、血条下方、名牌左右侧、头顶微偏、身旁与脚前空位，严格限制离自身距离（`MAX_OWNER_DIST = 40`），防止飘远误认；单行放不下时逐步收窄或折成两行，字号底线 `MIN_FONT_SIZE = 14` 保证清晰。
  - 按状态签名缓存最终布局（`placed`、`layout_rebuilds`），静止帧不重复算布局、不触发无谓重绘；敌人死亡、显隐、换位、角标变更或窗口尺寸变化时自动重排；不加常驻动画。
  - 可回退开关：`XTianqiWeakBadges.AVOID_ENEMY_OVERLAP = false` 回到原直绘头顶。
- 新增可红专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t926_enemy_badges.tscn`（137/137 过）：覆盖 T905 原现象复现与撤修必撞、1～6 敌人、大小首领混排、同敌 1～4 个角标、敌人死亡与换位重排、静止 60 帧不重算布局、手机模式与西游档不建角标。`反向验证.py` 撤掉避让修复与撤掉布局缓存均咬住。
- 实机前后对比截图已目检并入库 `00_项目管理/归档/交付截图/luiluu_t926/`：
  - 电脑 1280×720：`00_项目管理/归档/交付截图/luiluu_t926/t144_repro_before_pc_1280x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t144_repro_after_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t144_1to4_before_pc_1280x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t144_1to4_after_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t37_bossmix_before_pc_1280x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t37_bossmix_after_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t824_6foes_before_pc_1280x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t824_6foes_after_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t144_after_death_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t144_after_swap_pc_1280x720.png`。
  - 手机 1600×720：`00_项目管理/归档/交付截图/luiluu_t926/t144_repro_before_mobile_1600x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t144_repro_after_mobile_1600x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t144_1to4_before_mobile_1600x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t144_1to4_after_mobile_1600x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t37_bossmix_before_mobile_1600x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t37_bossmix_after_mobile_1600x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t824_6foes_before_mobile_1600x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t824_6foes_after_mobile_1600x720.png`。
  - 西游档前后对照（左改前｜右改后，`tianqi_weak_badges == null`）：`00_项目管理/归档/交付截图/luiluu_t926/xiyou_compare_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/xiyou_compare_mobile_1600x720.png`。
- 验证：`并行测试.py --jobs 1` 跑 `xiyou_t926_enemy_badges` 137/137、`t926_badge_shots` 1/1、`xiyou_tianqi_weak_1a` 227/227、`xiyou_tianqi_weak_b2` 61/61 全过；`语法检查.py` 0 问题；`发行空壳.py check` 0 退出码（144 个脚本，1560 个函数都有）；`工具回归.py` 26/26 全过。

## 交接板

- 下一步：由 cc 核查 `luiluu/t926` 后合入 `main`。
- 用户试玩说明：启封篇多敌战斗中前排敌人头顶状态角标自动避让后排名牌、血条与脸部，多角标自动紧凑排布；西游档画面无变化。
- 需要用户决定：无

## 进度账

- 无变化

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiWeakBadges.poll` | 3 处（`git grep -nE 'XTianqiWeakBadges\|tianqi_weak_badges\|poll\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/tianqi_weak_badges.gd' '03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_weak_b2.gd'`） | 调用方 3 处逐处结论：`tianqi_weak_badges.gd` 内部 2 处（`_process`、`refresh_layout`）用于节流与立即同步布局；`tests/xiyou_tianqi_weak_b2.gd:575` 1 处读 `view.shown`，签名与 `shown` 字典语义完全不变，已实跑 61/61 通过。 |
| `XTianqiWeakBadges.AVOID_ENEMY_OVERLAP` | 新增开关（默认 `true`） | 调用方 1 处逐处结论：仅在 `tianqi_weak_badges.gd` 内部控制是否启用敌人避让与收窄布局，置 `false` 即回退至原有直绘头顶；西游档 `make()` 返回 `null` 不走本路径。 |

## 云端

没跑云端：派单明确要求「跑场景用 并行测试.py，本机最多 1 个 Godot，不推云端整套」。`选测.py` 列出的其余 4 场 `xiyou_event_compare*` 为地图事件对照，与战斗内 `XTianqiWeakBadges` 绘制无直接关系，留待总装合批选测／全量覆盖。

## 待交叉核查

- 核查：cc。重点看：`modes/xiyou/battle/tianqi_weak_badges.gd` 的避让评分、贴图可见框缓存、签名缓存逻辑，以及 `tests/xiyou_t926_enemy_badges.gd` 断言是否扎实可红，结合 `00_项目管理/归档/交付截图/luiluu_t926/` 前后对比图复核。

## 本分支提交

见 `git log bf2811029..luiluu/t926`。
