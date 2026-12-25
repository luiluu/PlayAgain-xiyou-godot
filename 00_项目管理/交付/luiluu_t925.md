# 交付：luiluu/t925

- 车道／工作者：T925 里德光环接进战斗和地图（cc，claude-opus-5-6＋medium）
- 状态：进行中

## 接续要点（WIP 交接，2026-12-25）

派单写明「上下文压缩一次就提交 WIP 交接」，已压缩一次，所以在这里交。功能已全部接上、专项全绿，还差下面几件：

1. **要修：后排靠上的站位，环顶的「天」珠被右上队伍栏遮掉一截**（违反「上排不被裁」）。脚底在 (1044, 420) 时，珠心约在 y 272，队伍栏约占 x≥975、y≤272；暗珠要露全约下移 14 像素，亮珠约 27 像素（看截图量的，动手前请实测）。我打算在 `tianqi_reid_halo.gd` 的 `_place` 里只对这个站位把环往下挪，别的站位不动；没动手。修完补一条专项断言和一条反证。
2. **要修：截图工具的摆拍顺序**。`tests/t925_shots.gd` 的 `_act` 在指令窗已开着时才改道，所以图里指令栏写「人道」而环指天道。这是摆拍造成的；重拍前先设好道再开指令窗。
3. **截图要重拍、重看、提交**：放 `00_项目管理/归档/交付截图/luiluu_t925/`。还没放大看过的：手机地图各图、手机战斗的一部分、1280 新一轮战斗图；浅地砖那组（18,15）裁框没对准人物。要附的状态栏图是 `*_mid_icons`。
4. **反证没有结果**：清单 `04_验证/反向验证清单/xiyou_tianqi_reid_halo.json` 23 条，dry-run 都能定位，正式跑只起了头就停了（第 1 条要改完再跑才算数）。注意 `反向验证.py` 直接改工作树源码，中途停会留下改坏的文件，停后先看 `git status`。
5. **相关旧专项没跑完**：计划 25 场只跑了 `xiyou_tianqi_reid` 和本卡专项，其余 23 场没跑：xiyou_determinism、xiyou_battle_ui、xiyou_battle_layout、xiyou_battle_actor_size、xiyou_battle_stream、xiyou_battle_log、xiyou_appearance、xiyou_sukuna_fx、xiyou_gojo、xiyou_quality_icons、xiyou_side_status_order、xiyou_enemy_state_icon、xiyou_map_draw_batching、xiyou_map_balloon、xiyou_costume_battle、xiyou_tianqi_battle_seed、xiyou_tianqi_t566、xiyou_tianqi_t570、xiyou_ui_skin_battle、xiyou_skill_page、xiyou_actor_advanced、tianqi_jinran_bind、xiyou_tianqi_fukong_relic。
6. 收尾：补下面「动了的共用函数」的调用处数字，跑 `工具回归.py`、`交付自检.py`，状态改成可合并，再交小A 核。

## 变更记录草稿

## 2026-12-25 【cc·未经审查】T925 里德六道神环：战斗、地图和图标（dev.待定）

- 启封的里德背后有六道神环：指针转向当前道，当前的珠子和字发光、邻段染光，走过的道微亮，六道走满整圈闪一次再清空；倒下时隐去。
- 地图上正、左、右三向环在人后，背面在人前且淡；在队首或跟随队列里才画。
- 11701～11711 的状态和相关技能换成各自的图标，不再共用 2640。
- 普通里德（11 号）和西游档没有环。
- 玩家可见：启封里德在战斗和地图上有六道神环，六道状态各有自己的图标。

## 交接板

- 下一步：无
- 用户试玩说明：启封里德的神环和六道图标
- 需要用户决定：无

## 进度账

- 部分：待写

## 偏离

- 轮回·一～三用「天」图标，「定」用技能「定」自己的图标（415）：协调答复按 A 做。轮回三层和天道 11706 都是「天」，所以给轮回的图标加了层数角标；手机截图里「天」和「天＋3」能分清。
- 更衣换了形象时不画环。
- 没跑云端：`选测.py` 判定要跑整轮，派单规定整套只由合批跑。

## 验证

- 专项 `xiyou_tianqi_reid_halo` 65/65，`xiyou_tianqi_reid` 205/205（12-25 重跑）。
- 语法检查 1700 个 .gd、0 个问题；`发行空壳.py check` 通过；天启篇数据校验全部通过。
- 神环图集 `--check`：136 张，不同 0。
- 西游档同种子对照：敌群 2、30、90 各 3 个种子、各 6 回合，战斗记录和单位快照的指纹，新版与合并基准 9 组全同；同版跑两遍也全同。对照含普通里德（11 号）。范围只到战斗逻辑，没比画面。
- 云端：没跑云端，原因见「偏离」。

## 每帧开销（1280×720 战斗，本机）

- 每帧多 4 次绘制；脚本约 11.3 微秒（环停着时）。
- 渲染 CPU 中位数两轮：开 2.81／关 2.45 毫秒，开 3.34／关 3.52 毫秒，差别在波动里。
- GPU 读数为 0，没量到。手机实机没测。

## 可优化（流程／工具／效率）

- 建议：`反向验证.py` 收到停止信号时把正在改的源文件还原再退（现在会留下改坏的源码，本轮碰到一次，已还原），归工具车道。

## 动了的共用函数和开关

调用处还没逐处核，交付前要补数字和结论。

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic._view_now` | 待写 | 末尾多写一份里德快照（`XTianqiReid.view_into`） |
| `XBattleScene._play` | 待写 | 多认 `reid_dao`、`reid_layer` 两种事件 |
| `XBattlerSprite._process` | 待写 | 多调 `XTianqiReidHalo.update_sprite` |
| `XTianqiSkills.rec_state` | 待写 | 状态表可带 `icon` |
| `map_scene.gd` 的 `refresh_party_sprites` | 待写 | 末尾调 `update_map` |
| `ui/xui.gd` 图标入口 | 待写 | 370001～370009 分流到神环图标 |

## 本分支提交

- 9b4d74297 WIP：战斗、地图显示层和图标
- c5125f238 WIP：专项、截图工具、反证清单
