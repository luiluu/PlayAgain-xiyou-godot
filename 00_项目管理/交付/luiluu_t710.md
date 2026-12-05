# 交付：luiluu/t710

- 车道／工作者：T710 主线红灯修复：T693 与 T676 境支承伤冲突排查（小A，Gemini 4 Neon＋high，职级 P8）
- 状态：可合并
- 依据：总装 12-05 回报干净 `main` `bf6b2b781` 上 `xiyou_tianqi_brand_realm` 83/84（`FAIL t676.immortal_team_16pct`）；Kyo 12-04 事项 98 拍 `00_项目管理/归档/交付截图/luiluu_t536/T536_拍板卡_角色自带元素率.md` 选项甲（T693）；T676 不死队境支承伤 −16% 设计；公共规矩 v1.8＋附则 A。

## 根因与口径结论

1. **生产代码零冲突，双方口径均正确且完全正交**：
   - **T676 境支承伤（−16%）**：在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/damage.gd:471` 走独立乘区 `tianqi *= XTianqiBrand.taken_mult(b, a)`。实跑复现 `bf6b2b781` 确认：`tp = {base: -0.10, yingfeng: -0.06, total: -0.16}`，`net_none = 0.50337`（`0.75 * 0.85 * 0.94 * 0.84`），`dmg_on = 1924 / dmg_3a = 2061`、`ratio = 0.9335`（严格匹配 `0.84 / 0.90 = 0.9333`，容差 `0.005`），**T676 境支承伤完全正常**。
   - **T693 角色自带元素有效度封顶与乘算**：在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/damage.gd:495,499` 与 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_ledger.gd:1814-1872` 走 `resistance` 乘区。按 Kyo 12-04 事项 98 拍 `T536_拍板卡_角色自带元素率.md` 选项甲，装备固定抗性（满 −30% → `0.70`）与角色自带有效度（`bare_f = 0.90`）**相乘**（`0.70 * 0.90 = 0.63`），再乘随机词条（`0.60`）得 `resistance = 0.378`，对应不死队火伤净承伤 `net_fire = 0.50337 * 0.378 = 0.19027386`（打印 `0.1903`），**T693 实现完全符合拍板口径**。
2. **失败真正原因（测试期望过时＋失败 detail 漏字段）**：
   - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_brand_realm.gd:731` 在 T676 合入时（早于 T693）沿用了 T530 旧加算期望 `m_base * m_realm * (bare_f - 0.30) * 0.60`（`0.50337 * 0.60 * 0.60 = 0.1812132`），与 T693 乘算结果 `0.19027386` 差 `0.00906` 触发失败。
   - T693 合入时已同步改写 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t530_ledger_core.gd:607` 为 `m_base * bare_f * 0.70 * 0.60`，但因 `xiyou_tianqi_brand_realm.gd` 未静态引用 `XTianqiLedger`，当时选测未选中它而漏改该行。
   - 原测试第 736 行失败 detail 字典仅打印 `tp / net_none / want / ratio`，未打印 `net_fire / want_fire / bare_f`，导致日志看上去像是 `ratio 0.9335` 失败。

## 变更记录草稿

### 2026-12-05 【小A·T710·未经审查】修复主线红灯：同步不死队火抗期望至 T693 乘算口径并补 T693×T676 正交回归（dev.待定）
- 玩家可见：无（仅测试期望对齐与回归补强，生产代码与西游档零改动）。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_brand_realm.gd`：将 `_links_immortal_team()` 第 731 行火对口期望由旧加算 `(bare_f - 0.30) * 0.60` 对齐为 T693（Kyo 12-04 事项 98 拍 T536 拍板卡甲）乘算口径 `bare_f * 0.70 * 0.60`（与 `xiyou_t530_ledger_core.gd:607` 一致），并在失败 detail 中补全 `net_fire / want_fire / bare_f`；恢复 84/84。
- `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t693_actor_element_cap.gd`：新增 `t2_t710_brand_realm_taken_orthogonal`（14/14），锁死 T693 `resistance` 乘区（`0.70 × 0.90 × 0.60 = 0.378`）与 T676 `tianqi` 乘区（境支承伤 −16% → `0.84`、`dmg_on / dmg_3a ≈ 0.84 / 0.90`）正交相乘回归。
- 复核全仓 `03_再刷重制_Godot/01_Godot工程/tests/`：无其他遗留旧加算 `(bare_* - 0.30)` 期望。

## 验证结果

- **本机单跑（`--headless --audio-driver Dummy`）**：
  - `xiyou_tianqi_brand_realm.tscn`：`84/84`（`T676_IMMORTAL|realm_taken=-16.00%(base=-10.00%+yf=-6.00%)|none_net=0.5034|fire_net=0.1903|dual_net=0.4530|sure_net=0.5034|dmg_on=1924|dmg_3a=2061|ratio=0.9335`）
  - `xiyou_t693_actor_element_cap.tscn`：`14/14`
- **云端选测（`gh run watch 47490563470` 前台等完）**：
  - 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47490563470
  - 提交：`ac159a27ec`（`ci/luiluu/t710`，基准 `bf6b2b7811`），结果 `success`（2 个场景、1 片、片 1 耗时 1m19s）：
    - `xiyou_t693_actor_element_cap.tscn`：`14/14`
    - `xiyou_tianqi_brand_realm.tscn`：`84/84`
- **其余检查**：
  - `发行空壳.py check`：退出码 0（99 个脚本，1006 个函数都有）
  - 西游档零改动：本单未修改任何生产代码，两专项内 `t676.xiyou_zero_change` 与 `t4_xiyou_untouched` 均通过。

## 交接板

- 下一步：合并本单解冻主线后，可继续合并等待中的 T675、T677。
- 用户试玩说明：无（测试修复，玩家体验无变化）。
- 需要用户决定：无。

## 进度账

- 无变动（主线测试修复单）。

## 可优化（流程／工具／效率）

- 建议：在 `03_再刷重制_Godot/07_开发环境/选测对照.json` 的 `escapes` 中追加一条 `files: ["03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_ledger.gd"]` → `scenes: ["xiyou_tianqi_brand_realm.tscn"]`（原因：`xiyou_tianqi_brand_realm.gd` 不死队用例通过 `XDamage.calculate` 间接依赖 `XTianqiLedger.actor_element_rate`，静态引用选测不到；加进 `escapes` 可防止后续改账本抗性时再次漏选；预计几乎不增耗时，可归工具／总装顺手合入）。

## 动了的共用函数和开关

无（未修改 `core/`、`battle/`、`skin/` 下任何生产文件）。

## 本分支提交

- `ac159a27e` T710 修复主线红灯：同步 xiyou_tianqi_brand_realm 不死队火抗期望至 T693 乘算口径并补 T693×T676 正交回归
- 交付单入仓提交（见 `git log`）
