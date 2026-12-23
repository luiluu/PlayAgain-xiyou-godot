# 交付：luiluu/t864

- 车道／工作者：cc（claude-sonnet-5-6＋medium），单号 T864＋T859
- 状态：可合并

## 变更记录草稿

## 2026-12-23 【cc·未经审查】T864 测试固定存档种子；T859 两条时红时绿的测试（dev.待定）

- **T864**（97e0b1472）：新增只给测试用的入口 `modes/xiyou/core/seed_pin.gd`，测试公共启动 `tests/test_main_loop.gd` 打开它，之后新状态的 `orb_seed` 按固定序列派生（同一进程里相邻两份仍不同）。正常游戏 `base＝0`，照旧现取随机；发行包（template）里不认。要自己定种子的测试照旧直接写 `orb_seed`。
- 新专项 `xiyou_t864_seed_pin` 5 条。
- **范围**：只固定经 `并行测试.py`（含云端、检查.sh）跑的场景；直接起 godot 跑单场没有公共启动，不固定。`random_master`（世界／装备／战斗随机流的母种子，不进普通存档）没固定。
- **T859**（17e0be6cc）：两条都是测试问题，游戏没问题，没改游戏代码。`XRiftAlien.ALIGN_LOBBY = false` 只是换回旧阶段表，漩涡到三、四阶时守层者照样随机异化（战狂 ×1.5）；`XRift.stage()` 读配置里的过场记录，直接起 godot 会读到本机真实 options.json（四阶），`并行测试.py` 用临时 HOME（二阶）所以云端一直绿。两条改为关 `XRiftAlien.ENABLED`。

| 场景（临时 HOME，写入 rift1～4 过场记录，直接起 godot） | 改前 | 改后 |
| --- | --- | --- |
| `xiyou_tianqi_guardian_params` | 4 次红 3 次（`xiyou.same`，49425／74138） | 4/4 次 41/41 |
| `xiyou_smart_ai`（第 0 份） | 2 次全红（5348、5336／5355） | 3/3 次 5355/5355 |

## 验证

- T864 整套连跑两遍（GitHub，999 场 16 片，同一份代码 97e0b1472）：都通过；两遍逐场结果行一致（长行只比了前 200 字）。
  - https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/51322750926（偶发 `xiyou_tianqi_skill_debt`，单跑通过）
  - https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/51322765704（偶发 `xiyou_star_warehouse`，单跑通过；这条 11-27 起云端多次偶发，不是本单引入的）
  - 两场偶发首跑的失败输出没留下，原因没查。
- T859 云端选测：选测通过，17 场、6 片（提交 17e0be6cc，基准 97e0b1472）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/51386957717
- T859 续：另七个只关 `ALIGN_LOBBY` 的测试同样改关异化总开关。六个（2e4c3358b：`xiyou_combat`、`difficulty_troop`、`event_compare`、`floor_run`、`pet_capture`、`troop_events`，含分段共 17 场）云端指定场景全过：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/51400330468 ；第七个（b90a98c24：`xiyou_tianqi_pozhen_type`，小A 复核指出）本机 140/140，没跑云端（单场）。
- 两场偶发是不是同一个原因：没查到。本机重复跑 `star_warehouse` 8 次、`tianqi_skill_debt` 4 次全过（第 5 次被后台时限打断）。读代码：`skill_debt` 开战没给战斗随机种子（`random_master` 现取），又有按次数区间判的断言，我猜是它；`star_warehouse` 走按键输入和子进程，不像同一类。
- 顺带查 `xiyou_tianqi_follow_foe`（合批 1223b 整轮并行失败一次）：没有日志、没复现，没查到。读代码它没固定存档种子，猜是浸染词条每次不同；并行测试每场独立临时 HOME，基本不是抢存档。

## 交接板

- 下一步：无
- 需要用户决定：无

## 进度账

- 无变化（只动测试）

## 可优化（流程／工具／效率）

- 已做：另七个靠关 `ALIGN_LOBBY` 避异化的测试改关 `XRiftAlien.ENABLED`（回退：还原 2e4c3358b、b90a98c24）。
- 建议：直接起 godot 跑单场会读本机 options.json、写本机用户目录；单场也走临时 HOME（`并行测试.py`）更稳。
- 建议：`random_master` 也可经同一入口固定，先看有没有抽样类测试依赖它现取。

## 动了的共用函数和开关

| 函数／开关 | 调用方 | 逐处结论 |
| --- | --- | --- |
| `XState.orb_seed` 初值（新函数 `_new_orb_seed`） | 每个 `XState.new()` | 没固定时走原来的 `_fresh_seed()`，游戏行为不变；`_fresh_seed` 本身和它的另外两处调用没改 |

## 本分支提交

- 97e0b1472 T864
- 17e0be6cc T859
- 2e4c3358b T859 续（六个）
- b90a98c24 T859 续（第七个）
