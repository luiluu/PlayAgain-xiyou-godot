# 交付：luiluu/t926

- 车道／工作者：T926 敌人头顶角标避让（小A，gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-25 【小A·T926·未经审查】启封敌人头顶角标避让名牌、血条与脸并缓存布局（dev.待定）

- 玩家可见：启封篇战斗中，前排敌人头顶的状态角标不再盖住后排敌人的名牌、血条和脸部；多角标拥挤时自动挪到自身名牌侧／身旁空位或收窄换行显示，仍清晰可读；点选挪到名牌右侧的角标（鼠标与触屏）同样可直接选中所属敌人；敌人前踏、受击抖动或镜头推拉时角标同步平移不跳位；西游档战斗画面不变。
- 核心实现：
  - 公用角标组件 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/tianqi_weak_badges.gd`：
    - 统一按敌人站位原点（`s.home`，兜底 `s.position`）测量场上所有活着可见敌人的名牌矩形（含新皮肤菱形、胶囊底与状态图标）、血条矩形及贴图可见像素上半身脸区，并经 `screen_rect_to_field` 除以缩放换算视口安全区与 UI 障碍（兼容 1280×720、手机 1600×720 宽屏及镜头缩放）。
    - 按归属明确度依次尝试自身头顶正中、血条下方、名牌左右侧、头顶微偏、身旁与脚前空位，严格限制离自身距离（`MAX_OWNER_DIST = 40`），单行放不下时逐步收窄或折成两行，字号底线 `MIN_FONT_SIZE = 14`。
    - 敌人与我方角色布局分开缓存（`_enemy_sig`／`_actor_sig`、`enemy_layout_rebuilds`／`actor_layout_rebuilds`）：前踏、受击抖动仅按 `s.position - anchor_home` 实时平移重绘、0 次重排；镜头推拉与我方带角标角色走动／指令环变化 0 次触发敌人重排；只有角标增减、死亡、真换位（`home` 变）、窗口变化才重排；不加常驻动画。
    - 预扩障碍、惰性变体、字体测量缓存与核心锚点早停剪枝：本机六敌单次重排中位数由改前 **10.81ms**（1～2 角标）／**14.40ms**（2～4 角标）压降至改后 **2.15ms**（min 2.10／max 2.48）／**2.54ms**（min 2.52／max 2.61），均远低于 4ms。
    - 可回退开关：`XTianqiWeakBadges.AVOID_ENEMY_OVERLAP = false` 回到原直绘头顶。
  - 选敌点击命中 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_scene.gd`（`_nearest_target`）：
    - 选敌模式且启封角标存在时，先查 `tianqi_weak_badges.enemy_at_point(pos, _target_pool)`，点击或悬停在敌人角标（含名牌右侧）时优先选中角标所属敌人（与别敌身体重叠时以角标所属为准，鼠标与触屏共用）。西游档 `tianqi_weak_badges == null`，不走该分支。
- 复核返修（对应 `协作交接/核查报告/T926_复核.md` P2×2、P3×4）：
  - P2-1：`_nearest_target` 接入 `enemy_at_point`（含镜头缩放逆变换），鼠标、触屏及与别敌重叠均优先选中角标所属敌人。
  - P2-2：改按 `home` 布局＋实时偏移跟随，前踏／受击抖动／镜头推拉 0 次重排不跳位；六敌单次重排压至 2.15ms／2.54ms（< 4ms）。
  - P3-1：安全区与 UI 障碍经 `screen_rect_to_field` 除以缩放换算。
  - P3-2：敌我布局分开缓存，我方带角标角色走动与指令环变化 0 次触发敌人重排。
  - P3-3：`XTianqiWeakBadges.make` 层级改为 `z_index = 0`（`fx` 在 `field` 精灵之后、`ui` 窗口之前，角标画在精灵之上且画在指令环／技能列表／弹窗之下）；`enemy_at_point` 开头经 `_point_covered_by_window` 检查可见窗口／弹窗，被窗口盖住的角标不抢点选、且不恢复重排。
  - P3-4：专项 `xiyou_t926_enemy_badges` 的六敌墙钟耗时改为只打印，改用确定性次数断言（单次重排 `rb_delta == 1`，试排／变体上限 200／12 与 360／16，实测 161／10 与 335／14）把关，消除云端慢机偶发红。
- 新增可红专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t926_enemy_badges.tscn`（161/161 过）：覆盖 T905 原现象、1～6 敌、大小首领混排、同敌 1～4 角标、P2-1 鼠标／触屏／别敌重叠点角标选敌、P2-2 静止／前踏／受击／镜头推拉 0 重排、P3-1 除缩放、P3-2 我方走动 0 触发敌人重排、P3-3 窗口层级与被盖住不抢点选且 0 重排、P3-4 重排与试排次数预算、死亡与换位重排、手机模式与西游档无影响。`反向验证.py` 共 9 项均咬住。
- 实机前后对比截图已目检并入库 `00_项目管理/归档/交付截图/luiluu_t926/`：
  - 电脑 1280×720：`00_项目管理/归档/交付截图/luiluu_t926/t144_repro_before_pc_1280x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t144_repro_after_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t144_1to4_before_pc_1280x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t144_1to4_after_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t144_step_mid_pc_1280x720.png`（左静止｜右前踏 +36px 途中不跳位，rebuilds 4→4）、`00_项目管理/归档/交付截图/luiluu_t926/t144_skill_list_overlap_pc_1280x720.png`（技能列表盖在角标上方，文字无遮挡且 rebuilds 4→4）、`00_项目管理/归档/交付截图/luiluu_t926/t37_bossmix_before_pc_1280x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t37_bossmix_after_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t824_6foes_before_pc_1280x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t824_6foes_after_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t144_after_death_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t144_after_swap_pc_1280x720.png`。
  - 手机 1600×720：`00_项目管理/归档/交付截图/luiluu_t926/t144_repro_before_mobile_1600x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t144_repro_after_mobile_1600x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t144_1to4_before_mobile_1600x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t144_1to4_after_mobile_1600x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t37_bossmix_before_mobile_1600x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t37_bossmix_after_mobile_1600x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/t824_6foes_before_mobile_1600x720.png` → `00_项目管理/归档/交付截图/luiluu_t926/t824_6foes_after_mobile_1600x720.png`。
  - 西游档前后对照（左改前｜右改后，`tianqi_weak_badges == null`）：`00_项目管理/归档/交付截图/luiluu_t926/xiyou_compare_pc_1280x720.png`、`00_项目管理/归档/交付截图/luiluu_t926/xiyou_compare_mobile_1600x720.png`。
- 验证：`并行测试.py --jobs 1` 跑 `xiyou_t926_enemy_badges` 161/161、`t926_badge_shots` 1/1、`xiyou_battle_ui` 182/182、`xiyou_tianqi_weak_1a` 227/227、`xiyou_tianqi_weak_b2` 61/61 全过；`发行空壳.py check` 0 退出码。

## 交接板

- 下一步：由同一位 cc 复核 `luiluu/t926` 返修提交（P2-1、P2-2、P3-1、P3-2）后合入 `main`。
- 用户试玩说明：启封篇多敌战斗中前排敌人头顶状态角标自动避让后排名牌、血条与脸部，支持直接点击角标选敌，前踏受击时平滑跟随不跳位；西游档画面无变化。
- 需要用户决定：无

## 进度账

- 无变化

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleScene._nearest_target` | 2 处（`git grep -n '_nearest_target' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方 2 处逐处结论：`battle_scene.gd:2663`（鼠标悬停）与 `battle_scene.gd:2721`（鼠标／触屏点击选敌）均共用该入口，新增 `enemy_at_point` 仅在 `_target_mode == "enemy"` 且启封角标非空时优先命中角标所属敌人；西游档与选我方完全走原路径，不受影响。 |
| `XTianqiWeakBadges.poll` | 3 处（`git grep -nE 'XTianqiWeakBadges\|tianqi_weak_badges\|poll\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/tianqi_weak_badges.gd' '03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_weak_b2.gd'`） | 调用方 3 处逐处结论：`tianqi_weak_badges.gd` 内部 2 处（`_process`、`refresh_layout`）用于节流与立即同步布局；`tests/xiyou_tianqi_weak_b2.gd:575` 1 处读 `view.shown`，签名与 `shown` 字典语义完全不变，已实跑 61/61 通过。 |
| `XTianqiWeakBadges.AVOID_ENEMY_OVERLAP` | 新增开关（默认 `true`） | 调用方 1 处逐处结论：仅在 `tianqi_weak_badges.gd` 内部控制是否启用敌人避让与收窄布局，置 `false` 即回退至原有直绘头顶；西游档 `make()` 返回 `null` 不走本路径。 |

## 云端

没跑云端：派单明确要求「跑场景用 并行测试.py，本机最多 1 个 Godot，不推云端整套」。

## 待交叉核查

- 复核：同一位 cc。重点看 `b7781662e..HEAD` 收尾区间：P3-3 `z_index = 0` 与 `_point_covered_by_window` 防抢点选且不恢复重排、P3-4 墙钟改只打印＋次数断言把关，以及 `00_项目管理/归档/交付截图/luiluu_t926/t144_skill_list_overlap_pc_1280x720.png`；西游档零改动。

## 本分支提交

见 `git log bf2811029..luiluu/t926`。
