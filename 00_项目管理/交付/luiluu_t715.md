# 交付：luiluu/t715

- 车道／工作者：T715 T438 脚手架选装缓存跨线路复用修复（小A，Gemini 4 Neon＋high，职级 P8）
- 状态：可合并
- 依据：T692 R2 复核根因（`03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t438_d271_benchmark.gd:52,612-644` `_pick_cache` 跨线路顺序复用）；公共规矩 v1.8＋附则 A。

## 变更记录草稿

## 2026-12-05 【小A·未经审查】T715：T438 脚手架选装缓存跨线路与主攻倾向复用修复（dev.待定）

- 根因复现：`03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t438_d271_benchmark.gd:612-644` 的 `_pick_db_item` 通过 `_role_gear_score(p, role, w, et)` 依赖角色主攻权重 `w = K.main_weights(a)` 以及 `a.can_equip(item)`，但进程级静态缓存 `_pick_cache` 旧键仅含 `(actor_id, level, et, role, min_req, max_req, min_grade, max_grade, neutral_dummy)`，漏掉 `w`、当前线路与可穿戴能力特征且跨线路不清空。B 队 36 层角色 99「小明」基础物魔相等（1640/1640），同队 118 咕咕嘎嘎在不同线路／种子下掷出的随机光环词条使小明在 `war` 线 `w={"atk":1.0}`、在 `death` 线 `s1` 为 `w={"mat":1.0}` 而 `s2/s3` 为 `w={"atk":1.0}`；旧缓存在 `--lines=war,famine,death,plague` 下污染 `death|s1`，在 `--lines=death,war` 下又由 `death|s1` 反污染 `death|s2,s3` 与 `war|s1,s2,s3` 的副手（栏 1，`4075 三环剑` vs `4285 双鱼念气瓶`）与饰品（栏 9，`4115 苍苍白骨` vs `4116 和煦`）两栏，导致开场血量与回合中位随线路／种子顺序漂移。
- 修复范围（只动测试脚手架，不动游戏本体逻辑）：
  - 修改 `03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t438_d271_benchmark.gd`：新增 `_pick_cache_key`（含当前线路 `_current_line_key()`、规范排序后的主攻权重 `_weights_key(w)`、`can_equip` 能力与全局开关签名 `_equip_capability_key(a, et)` 及原有 9 字段）与 `clear_pick_cache()`；在 `_run()` 起始及 35/36 层 `for ln_raw in lines:` 切线前清空 `_pick_cache`。保持 `_pick_db_item` 方法签名不变，兼容全部子类与 `vp_elem_c.gd`。
  - 新增专项回归 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t715_pick_cache_isolation.tscn`（`tests/xiyou_t715_pick_cache_isolation.gd`、`.gd.uid`）：覆盖缓存键维度与规范键序、清空行为、冷跑 vs 热跑、正序 `war→death` vs 反序 `death→war`、同线换种子顺序（`death` 线 `s2→s3→s1`）的装备散列与开场血量一致，以及 36 层 B 队实打战斗逐场相等（44/44 通过）。
- 全矩阵同口径核验（35～36 层 × A/B/C/D × 4 线 × 3 队 × 3 种子 = 288 场冷缓存对照）：287/288 场与原 `--lines=war,famine,death,plague` 装备散列与 `party_hp0` 完全一致；唯一 1 场变化为此前被 `war` 线缓存污染的 `B|36|death|t0|s1`（`party_hp0` 由被污染的 `1803353` 恢复为自身冷跑真值 `1805851`，`death|s2,s3` 保持 `1973059, 2046762`、`war|s1,s2,s3` 保持 `1865975, 1864269, 1734856` 不变）。端到端 CLI 实跑 `--lines=war,death` 与 `--lines=death,war`（`--templates=B --floors=36 --teams=1 --seeds=1,2,3 --max-turns=15`）逐场 JSON 全字段完全一致。
- 验证：
  - 专项回归：`tests/xiyou_t715_pick_cache_isolation.tscn` **44/44** 通过（`--headless --audio-driver Dummy`、临时 `HOME`）。
  - 云端选测：通过（提交 `ef26fd463e`，17 个场景 / 4 片，最长一片 3.4 分钟），运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47530981704 。
  - `03_再刷重制_Godot/07_开发环境/发行空壳.py check` 退出码 0（100 个脚本、1019 个函数齐全）。

## 交接板

- 下一步：无新增待办（T715 交付后可合入主线，供后续 T438 及各子类矩阵量数统一沿用无顺序依赖的选装缓存）。
- 用户试玩说明：无（纯测试脚手架与回归测试，无玩家可见变化）。
- 需要用户决定：无。

## 进度账

- 无主表进度项变更（量数脚手架工具修复与回归测试补齐）。

## 可优化（流程／工具／效率）

- 已做：`_pick_cache_key` 纳入权重 `w` 与可穿戴能力签名，使同线内同倾向多种子仍可命中缓存，不退化量数耗时（CLI 双序 6 场实跑均为 `100.9s`），且避免仅靠每线清空漏防同线换种子污染（回退方式：回滚本分支提交即可恢复旧缓存键）。

## 动了的共用函数和开关

无（未改动 `modes/` 下任何 `core/`、`battle/`、`skin/` 文件；仅修改测试脚手架 `03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t438_d271_benchmark.gd` 内部静态缓存键与清空调用，`_pick_db_item` 对外签名不变）。

## 本分支提交

- `ef26fd463` T715 修复 T438 脚手架 _pick_cache 跨线路与主攻倾向复用并补线路顺序回归
- 本交付单由收尾提交加入
