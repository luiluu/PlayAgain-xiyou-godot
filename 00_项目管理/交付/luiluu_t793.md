# 交付：luiluu/t793

- 车道／工作者：T793 七印追加伤首领锁（cc，Sonnet 5.5＋medium）
- 状态：可合并

## 变更记录草稿

## 2026-12-10 【cc·未经审查】T793 启封七印追加伤不再绕过七首之龙段底锁、生存战锁血、混子之盾累计（dev.待定）

- 问题：`XTianqiQiyinEffects._lose_hp`（疫回合末、判决、落星、溢出、灰镰处决、殉印替挡共用的裸扣血入口）只吃护盾，不过 `XTianqiQiyinDragonRun.hp_damage`（段底锁）、`XTianqiHorsemen.hp_damage`（生存战锁血、混子之盾累计）。实测：龙离段底 5 点时一次落星直接打到 0；生存战骑士 10 血时疫、判决、落星把它打死；混子之盾不记这些伤害。
- 逐处查是不是有意：七处调用的注释只写「去全队 ×6、按我方能力算的绝对值直接扣血」（O-470），没有任何一处写要绕过首领锁；O-470 只管数值缩放。全部判定为疏漏，没有需要 ask 的。
- 修法：`_lose_hp` 扣血前先过 `XTianqiQiyinDragonRun.hp_damage`（段底锁）和新增的 `XTianqiHorsemen.extra_loss`（生存战留 1 点、混子之盾累计）。只夹上限、记累计，不改伤害数值、不改 ×6 换算、不改触发次数、不碰随机序列。
- 没用 `execute_hp_damage` 的原因：它会重新乘一遍增伤、减伤、导入平衡等（数值会变，违反「普通敌人伤害数值不变」），所以只复用其中两道首领锁的函数。`extra_loss` 不记 `hit_knight`（那是命中记账，七印追加伤不算「这次行动打过混子」）。
- 玩家可见：无（启封档首领战里，七印追加伤不再打穿首领锁）。

## 交接板

- 下一步：无
- 用户试玩说明：打七首之龙时疫、判决、落星不会在一段内把龙打穿段底；骑士生存战里骑士打不死
- 需要用户决定：无

## 进度账

- 无

## 可优化（流程／工具／效率）

- 建议：`XTianqiQiling.cap`（器灵单下上限）也不覆盖 `_lose_hp`；七印追加伤目前不吃单下上限，若要一致另开卡（本卡没动，不是首领机制锁）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiQiyinEffects._lose_hp` | 7 处（`git grep -nE '_lose_hp\(' -- 03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_qiyin_effects.gd`） | 7 处逐处结论：367 疫、541 殉印反击判决、572 判决、643 落星、683 溢出、589 灰镰处决（只处决非首领普通敌人，锁不触发，行为不变）都只在目标是七首之龙或骑士时夹值；1081 殉印替挡目标是我方，两道锁都只认敌方首领，不变。普通敌人和西游档（`_active` 为假不进）行为不变 |
| `XTianqiHorsemen.extra_loss`（新增，只被 `_lose_hp` 调用） | 1 处（`git grep -n 'extra_loss' -- '*.gd'`） | 新函数无旧调用方；`active(logic)` 为假直接返回原值 |

## 同名函数

- `alien_battle.gd tick_corrosion`（腐蚀每回合 2% 掉血，原 416 行）：**已补**。实测疫囊者（异化 pest）把腐蚀传给全体敌人，战争、瘟疫、饥荒、死亡四骑士和战争生存战骑士都会中；七首之龙实测不中（探针未传上）。修法：目标是敌人（`XEnemy`）时，扣血量先过 `XTianqiQiyinDragonRun.hp_damage` 和 `XTianqiHorsemen.extra_loss`，我方目标零改动。镜像反噬（552 行 `root.subject`）不在本卡范围，没动。
- `tianqi_horsemen.gd:1353 _lose_hp`：调用 605、608、610、625 目标是我方；1258 `_devour` 目标是骑士吃的小怪；都不是首领锁对象，无同样问题。

## 测试

- 新专项 `xiyou_tianqi_qiyin_boss_lock`（21 项，含腐蚀 6 项：生存战骑士留 1 点、混子之盾累计、龙段底锁；反向：我方、普通敌人照扣 2%，骑士血多时照扣）：真七首之龙、真战争生存战骑士、真瘟疫骑士，白印疫走 `end_turn`，殉印判决走 `begin_action→after_apply`，落星、`_lose_hp` 直接调。反向：普通敌人不受锁、龙最后一段不锁、盾未开不累计、西游档不变。
- 修前 8 项失败（腐蚀 3 项修前也失败；龙疫／判决／落星／直扣越过段底，生存战疫／判决／落星打死骑士，混子之盾不累计），修后 21/21。
- 本机选测 `--jobs 2`：tianqi_qiling、xiyou_tianqi_{death,famine,horsemen,horsemen_battle,no_x6,plague,plague_cap,qiyin_altar,qiyin_effects,qiyin_endgame,qiyin_equip,qiyin_redirect,qiyin_seq_kill,qiyin_dragon,qiyin_dragon_run,war,zhengdao_knights,followup_kill}、xiyou_determinism（372/372）、xiyou_t538_hp_audit、xiyou_alien_{battle,affix,config,hide}，全过。
- 没跑云端（任务指定只跑本机）；没跑全量检查。

## 本分支提交

- 见 `git log luiluu/t793`

- 另有 alien_battle.gd tick_corrosion 补锁提交
