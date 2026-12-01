# 交付：luiluu/t640

- 车道／工作者：T640 法宝浸染：取消未存档星级仓库取出后凭条失效（小A，Neon＋high，P8）
- 依赖：基于已合入 T598（`dev.988`，`0ae4dc7a0`）的 `main`
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【小A·T640·未经审查】法宝浸染：取消未存档星级仓库取出恢复原凭条与本档记录（dev.待定）

- 依据：小o 对 T598 R4 的换家复核补报 P1-2（私密仓 `协作交接/核查/核查_T598_R4_小o.md`）；在合入 R5 后的 `main`（`0ae4dc7a0`）上用独立复现脚本确认同档取消、外档取消两路均稳定复现（同档放回重签新凭条、外档放回丢失原凭条，重读原档取回并开浸染读档后 `bound_item == null`、四阶本命失联且待选无法结算）。
- 修复：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/star_warehouse.gd`（`deposit_gear`）：把 `_take_pending(token)` 取出的未提交取出事务快照 `undo` 传给 `XTianqiJinran.before_star_deposit(s, rec, undo)`。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_jinran.gd`（`before_star_deposit`）：当 `undo` 事务快照中带有原存仓凭条 `tq_jinran_wh` 且装备仍具 `jinran` 字段时，直接从快照恢复原凭条写入 `rec[WH_KEY]`（不再重签也不丢失）；若为本档取消（`rec.instanceId` 命中本档 `bound`/`wh_rebound`），返回 `aid|undo_token`，写盘成功后 `commit_star_deposit` 同步恢复本档 `wh_receipts[aid]` 并清理 `wh_rebound[aid]`；若为外档取消（含天启外档与西游档），返回 `|undo_token`，写盘成功后 `commit_star_deposit` 跳过不改外档记录、仅随实物把原凭条退回仓库；写盘失败时 `rollback_star_deposit` 照常剥离 `rec[WH_KEY]` 并由 `_restore_pending` 保留事务快照供重试。
  - 西游档零改动：普通西游装备不含 `jinran` 字段、`before_star_deposit` 直接空返回；即使西游档临时取出并放回天启本命，也仅随实物退回原凭条、`commit_star_deposit` 不触碰西游档 `flags`。
- 回归与验证：
  - `03_再刷重制_Godot/01_Godot工程/tests/tianqi_jinran_bind.gd` 新增 2 组回归（总计 63→65 项），保留全部既有跨档／同源分档隔离断言及 R5 两条回归（`mv_star_wh_foreign_coef_plain`、`mv_star_wh_stored_reload_withdraw`）：
    - `mv_star_wh_cancel_same_save`：同档存仓并存档 → 临时取出（消费原凭条并写 `wh_rebound`）→ 验证 `seal_failed` 写盘失败回滚不漏凭条 → 取消放回恢复原凭条与本档 `wh_receipts`、清 `wh_rebound` → 同会话连续二次临时取出取消 → 读原档取回、保存、开浸染读档，仍是四阶本命且待选可结算。
    - `mv_star_wh_cancel_foreign_save`：原档存仓并存档 → 天启外档临时取出（含 `seal_failed` 回滚）未保存即放回（恢复原凭条、外档 `flags.tianqi.jinran` 零改动）→ 西游档临时取出未保存即放回（恢复原凭条、西游档无 `tianqi` 写入）→ 读原档取回、保存、开浸染读档，仍是四阶本命且待选可结算。
  - 本机前台实跑（`--headless --audio-driver Dummy`）：
    - `tests/tianqi_jinran_bind.tscn`：65/65（退出 0）
    - `tests/tianqi_jinran.tscn`：51/51（退出 0）
    - `tests/xiyou_star_warehouse.tscn`：99/99（退出 0）
  - 门禁：`发行空壳.py check` 退出 0；`天启篇存档登记.py` 退出 0；`天启篇数据校验.py` 退出 0；`工具回归.py` 24/24 全部通过。
  - 云端选测：通过（提交 `a85212e45d` → `ci/luiluu/t640`，基准 `0ae4dc7a03`，16 个场景、3 片全过，最长一片 4.3 分钟，https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46672617111 ）。
- 文字：不涉及（未新增或修改任何玩家可见字串）。

## 优化登记草稿

无

## 交接板

- 下一步：合并后关闭 T640（T598 P1-2）。
- 用户试玩说明：无（`XTianqiJinran.ENABLED` 开关默认关）。
- 需要用户决定：无。

## 进度账

- 天启篇·启封 法宝浸染：补修 T598 R4 复核 P1-2（取消未存档星级仓库取出恢复原凭条与本档记录）。

## 可优化（流程／工具／效率）

无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XStarWarehouse.deposit_gear` | 42 处（`git grep -nE '[^[:alnum:]_]deposit_gear[[:space:]]*\(' -- '*.gd'`） | 调用方 42 处逐处结论：仅新增把已取出的 `undo` 事务快照透传给 `XTianqiJinran.before_star_deposit`；函数签名与返回值不变，无 `jinran` 字段或无未提交取出快照时路径与原行为完全一致，西游档及 41 处测试／UI 调用不受影响 |
| `XTianqiJinran.before_star_deposit` | 2 处（`git grep -nE '[^[:alnum:]_]before_star_deposit[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：含自身定义 1 处与 `star_warehouse.gd:139` 调用 1 处；第 3 参数 `undo: Dictionary = {}` 带默认值保持兼容，仅在 `undo.rec` 含原凭条 `tq_jinran_wh` 时恢复原凭条而不重签或丢失，普通存入及非天启装备行为不变 |

## 本分支提交

- `a85212e45` T640 法宝浸染：取消未存档星级仓库取出时从事务快照恢复原凭条与本档记录（T598 P1-2）；专项 65/65、51/51、99/99
