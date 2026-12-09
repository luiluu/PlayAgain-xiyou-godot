# 交付：luiluu/t681

- 车道／工作者：T681（T013 3C 天启篇道法本体＋剩余 10 条境支联动全接线＋D271 五档三种子同种子消融）／小A（Gemini 4 Neon＋high，职级 P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-09 【小A·T681·未经审查】T013 3C 天启篇道法本体、剩余 10 条境支联动全接线（含 2K 劫印补接）与五档同种子消融（dev.待定）

- 依据：Kyo 12-03 事项 73；私密仓 `协作交接/拆卡草稿/T522_后续卡草稿.md` 第二节 3C、`协作交接/派单/T513_二三期拆卡.md` 第 49 行、`重制设定/天启篇_原版养成线重做方案_v0.2.md`／`v0.3.md` 第三节第 5 条、`重制设定/天启篇_全局数值预算_v0.16.md`（附表一 3C）与 `v0.17.md`、D290；协调 12-09 批复（选 A 完整做齐 3C，扩文件授权，`benxian` 维持 `hidden: true`，顺手补接 2K 劫印，三项未定数先标暂定落表待 Kyo 定）。只管天启篇，西游档零改动（`XTianqi.active`／`XTianqiBrand.on` 守卫）。
- 玩家可见：天启篇闭关页新增「道法」入口（不染／砥柱／迎劫各悟 1 个、每人上限 3 个，三选一／选清心五选一，候选钉住不重选、悟后不可重选），天启篇 9 种道法与全部剩余境支联动实装生效；西游档零改动。
- **数据表与校验（`modes/xiyou/tianqi_data/brand.json`、`03_转换工具/天启篇数据校验.py`）**：
  - 在 `brand.json` 新增 `realm.daofa` 段：全整数参数（附则 E 零小数），`slots: [1, 3, 5]`、`base_choices: 3`、`max_count: 3`、`full_from_realm: 4`、`half_scale_pct: 50`、`full_scale_pct: 100`，列齐 9 种天启篇重做道法（连击／分神／灵台／本命兵／灵根／回春／金身／破甲／护法），三项暂定数标 `provisional: true`（见下文「暂定数，待 Kyo 定」）；第 19 条逆命本线支 `benxian` 维持 `hidden: true` 不动。
  - 同步在 `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 增补 `realm.daofa` 校验规则并跑到 0。
- **3C 天启篇道法本体与独立回退开关（`tianqi_brand_realm.gd`、`zhenqi.gd`、`actor.gd`、`damage.gd`、`battler.gd`、`battle_logic.gd`）**：
  - 新增独立回退开关 `XTianqiBrandRealm.DAOFA_ENABLED := true`（O-待定；`false` 关闭天启篇 9 种新道法与闭关悟道法入口，同时在 `XTianqiBrand.on()` 守卫下剥离原版大额道法被动标签与旧护法／金身／破甲入口，避免回退时向天启篇泄漏原版 +333% WPNM 等数值；西游档零改动）。
  - 悟道法流程：不染(1)／砥柱(3)／迎劫(5) 心魔立境选完境支后自动直跳悟道法页（普通逛境支页仍回一览，不破坏既有流程），闭关角色页新增「道法（已悟 N/3）」入口；候选走世界流 `s.world_random().next_index_mod(..., "tianqi_daofa")` 掷出并钉住在 `zhenqi.brand_daofa_roll`（含本命兵／灵根随机专精项），读档不变（`XZhenqi.from_save` 仅在本来存在时保留，西游档逐字节不变）；已悟满 3 个或已选槽位不可重选。
  - 9 种重做道法全部实装（真形前 50%、真形起 100%，本命兵叠锋骨 +50%，全部三道法叠问天 +30%，整数截断）：
    - **本命兵**（`damage.gd`）：装备指定武器时技能伤 +10%（锋骨 +15%、锋骨+问天 +19%）进技能伤池 `frame.normalAdd`。
    - **灵根**（`damage.gd`）：指定元素伤 +10%（问天 +13%）进元素伤池 `frame.elementAdd`。
    - **回春**（`damage.gd`）：施法者给出 HP 治疗 +10%（问天 +13%）。
    - **金身**（`zhenqi.gd`→`battler.gd`）：自身获得护盾 +20%（问天 +26%）。
    - **破甲**（`zhenqi.gd`→`battler.gd`）：攻击附加 2 回合降防 10%（问天 13%），对首领整数减半（5%／问天 6%）。
    - **护法**（`tianqi_brand_realm.gd`、`battle_logic.gd`）：常驻承伤 −10%（问天 −13%）进承伤池 `taken_parts.daofa_hufa`（不叠原版 −30%），并每场 1 次替 HP<30% 队友挡 1 次敌方单体伤害［暂定］。
    - **分神**（`battle_logic.gd`）：每场 1 次替身挡下 1 次敌方单体攻击／减益技能。
    - **连击**（`battle_logic.gd`）：普攻 25%（真形前 12%、问天 32%）追加 1 击，走 `XTianqiLedger.take_extra` 计入每回合最多多动 1 次上限［暂定］。
    - **灵台**（`battle_logic.gd`）：战后保留 30%（真形前 15%、问天 39%）TP、上限 50 存 `zhenqi.brand_daofa_tp`，下场开战自动恢复并清除［暂定］。
- **剩余 10 条境支联动全接线（T676 留 3C 的 9 条＋补接 2K 劫印 1 条）**：
  - **涤尘**（`battle_logic.gd`）：回合末 15% 几率自身清除 1 个可清除有害状态（走战斗随机流 `rule`，不碰不可清状态与死亡）。
  - **清心**（`tianqi_brand_realm.gd`）：悟道法候选由 3 扩至 5。
  - **映元**（`tianqi_elements.gd`）：打中本层弱点系且造成正伤害回复自身最大魔法 3%（受绝粮 `XTianqiHorsemen.starved` 约束）。
  - **锋骨**（`tianqi_brand_realm.gd`）：道法本命兵加成 ×1.5（+10% → +15%）。
  - **回澜**（`damage.gd`、`battler.gd`）：施法者给出的 HP 治疗与护盾 +6%。
  - **积沙**（`tianqi_affix_battle.gd`）：技能 MP／TP 消耗 −6%。
  - **照形**（`tianqi_alien_affix.gd`）：非终焉级（侵染／蚀骨／化形 `lv<3`）异化词条收益项 +20%（临终攻、节俭减耗、带毒几率；终焉级 `lv==3` 排除、代价项不放大）。
  - **劫印**（`tianqi_runewords.gd`，补接 2K）：生效符文之语「数」段全部 5 类（攻／治／守／盾／减益命中）经 `_effective_pct` 调 `runeword_num_scaled_pct` 整数 ×1.5（例 +15% → +22%）。
  - **逆鳞**（`tianqi_rewards.gd`）：四件骑士遗物代价项减三成（−30%：战争承伤 +15%→+10.5%、瘟疫出伤 −22%→−15.4%、饥荒受疗 −33%→−23.1%、死亡暴击倍率 0.0→0.30 / 0.5→0.65）。
  - **问天**（`tianqi_brand_realm.gd`）：三个道法效果 +30%。
- **验证与消融**：新建专项 `tests/xiyou_tianqi_t681_3c.tscn` 60/60；8 个本机关联网回归专项全过（含西游 `xiyou_zhenqi_daofa` 70/70、`xiyou_zhenqi_break` 87/87）；D271 五档（X/A/B/C/D）× 33 层 × 3 种子 × 3 模式共 45 场同种子消融 0 中止（`all_off → daofa_off → all_on` 全体回合中位 `13.0 → 8.0 → 5.0`）；云端整轮（`--mode full`）916/916 场景、16/16 片全部通过（run `48242825530`）。

## 暂定数，待 Kyo 定

以下 3 项道法在《原版养成线重做方案 v0.2／v0.3》中仅定方向未给整数，经协调 12-09 批复先按全整数落入 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/brand.json`（均标 `"provisional": true`），请 Kyo 拍板最终数（改表即可生效，无需改代码）：

| 道法 | `brand.json` 键 | 本单暂定整数（真形起全额） | 真形前（50%）／叠问天（+30%） | 说明 |
| --- | --- | --- | --- | --- |
| 连击 `lianji` | `effect.chance_pct` / `extra_hits` | 普攻 **25%** 几率追加 **1** 击 | 12% ／ 32% | 走 `XTianqiLedger.take_extra`，计入每回合最多多动 1 次预算 |
| 灵台 `lingtai` | `effect.keep_tp_pct` / `tp_cap` | 战后保留 **30%** 当前 TP，上限 **50** | 15% ／ 39%（上限固定 50） | 存 `zhenqi.brand_daofa_tp`，下场开战自动带入并清除 |
| 护法 `hufa`（替挡部分） | `effect.guard_hp_below_pct` / `guard_per_battle` | 每场 **1** 次，替生命低于 **30%** 队友挡 1 次敌方单体伤 | 次数与血线固定 | 常驻承伤 −10% 为稿定数，仅替挡血线与次数为暂定 |

注：第 19 条逆命本线支 `benxian` 照 T676 与协调 12-09 拍板继续维持 `hidden: true` 不动。

## 交接板

- 下一步：交 cc Opus 换家核查；请将「暂定数，待 Kyo 定」3 项转 Kyo 拍板；T013 三期 3A／3B／3C／3D 现已齐备。
- 用户试玩说明：天启篇闭关角色页新增「道法」入口与破境悟道法流程，9 种天启篇道法与全部 18 条通用境支联动均已实装生效；天启篇未开放，闭关临时道法界面文字待小A 文字审；西游档零改动。
- 需要用户决定：上述 3 项道法暂定整数（连击 25%、灵台 30%/上限 50、护法替挡 HP<30% 每场 1 次）请 Kyo 拍板。

## 进度账

- 部件 9（数值总账与养成，T013 3C 道法本体＋剩余 10 条境支联动全接线＋五档机制消融）：完成 +0.06（天启篇 9 道法、世界流钉住 3/5 选 1、剩余 10 条境支联动含 2K 劫印全部实装并过云端整轮 916 场景与 45 场五档消融）。

## 可优化（流程／工具／效率）

- 已做：`03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t681_3c_ablation.gd` 支持只读 `--seed-only=<sd>` 与 `--tag=<suffix>` 参数，在不改变 `seeds` 长度与四线轮转顺序的前提下把慢档位（X／A）按单种子分片运行，单次 Godot 调用稳定在 45～110 秒内（删参数即可回退）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiBrandRealm.DAOFA_ENABLED`（新增独立开关，O-待定） | 5 处生产读写／声明（`git grep -n 'DAOFA_ENABLED' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`tianqi_brand_realm.gd:39,76`、`actor.gd:755`）及测试／消融脚本 | 默认 `true`；关为 `false` 立即关闭天启篇 9 种新道法与闭关悟道法入口，且不向天启篇泄漏原版 +333% WPNM／旧护法／金身／破甲；西游档不受影响。 |
| `XTianqiBrandRealm.page` / `pick_page` / `set_page` | 4 处生产调用（`git grep -nE 'XTianqiBrandRealm\.(page\|pick_page\|set_page)\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`zhenqi.gd:1003,1004,1005,1006`） | 新增可选参数 `node = {}` 与 `from_trial = false`；旧调用签名完全兼容，仅破境心魔后带 `from_trial=true` 在不染／砥柱／迎劫选完境支后直跳悟道法，普通换支仍回分支一览（`xiyou_tianqi_brand_realm` 86/86 全过）。 |
| `XZhenqi.shield_effect_bonus` | 1 处生产调用（`git grep -nE 'XZhenqi\.shield_effect_bonus\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`battler.gd:330`） | 仅在 `XTianqiBrand.on()` 为真时分流至 `XTianqiBrandRealm.daofa_shield_in_bonus(b)`；西游档走原逻辑（`xiyou_zhenqi_daofa` 70/70 全过）。 |
| `XZhenqi.hp_damage` | 1 处生产调用（`git grep -nE 'XZhenqi\.hp_damage\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`battle_logic.gd:3803`） | 仅在 `XTianqiBrand.on()` 为真时跳过原版护法 −30%（天启篇护法 −10% 改入 `taken_parts.daofa_hufa`）；西游档原样（`xiyou_zhenqi_daofa` 70/70 全过）。 |
| `XZhenqi.pojia_rate` | 1 处生产调用（`git grep -nE 'XZhenqi\.pojia_rate\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`battler.gd:622`） | 新增可选参数 `target = null`，`battler.gd:622` 传入 `self`；仅在 `XTianqiBrand.on()` 为真时走天启篇 10% 降防（首领整数减半），西游档原样。 |
| `XZhenqi.skill_view` | 1 处生产调用（`git grep -nE 'XZhenqi\.skill_view\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`actor.gd:787`） | 仅在 `XTianqiBrand.on()` 为真时分流至 `XTianqiBrandRealm.daofa_skill_view`（剥离原版大额被动标签）；西游档原样；`actor.gd:745,755` 同步加入 `daofa_view_sig` 与三开关防缓存陈旧。 |
| `XBattler.add_shield` | 13 处生产调用（`git grep -nE '\.add_shield\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 仅当 `value > 0` 且施法者激活天启篇境支回澜时乘 `1.06`；西游档与开关关时 `heal_shield_out_pct` 恒返回 0，零影响。 |
| `XTianqiRunewords`（`attack_mult`／`heal_mult`／`guard_mult`／`shield_mult`／`debuff_rate_add`） | 5 处生产调用（`damage.gd:530,531,664`、`tianqi_skills.gd:1881`、`battle_logic.gd:3941`） | 统一经 `_effective_pct(a, rec)` 调 `XTianqiBrandRealm.runeword_num_scaled_pct` 接入迎劫境支劫印（×1.5 整数截断）；未选劫印或西游档恒原值（`xiyou_tianqi_runewords` 46/46、`xiyou_tianqi_runeword_sigs` 48/48 全过）。 |
| `XTianqiRewards.hp_damage` / `cri_mult` | 2 处生产调用（`battle_logic.gd:3739`、`battle_logic.gd:3360`） | 仅在佩戴四骑士遗物且激活天启篇境支逆鳞时将代价项缩 30%；未选逆鳞或西游档原样（`xiyou_tianqi_rewards` 81/81 全过）。 |
| `XTianqiAlienAffix`（`param_rate`／`cost`／`after_apply`） | 3 处生产调用（`tianqi_affix_battle.gd`） | 仅在装备非终焉级（`lv<3`）天启异化词条且激活境支照形时将收益项整数放大 +20%，终焉级与代价项不动（`xiyou_tianqi_alien_affix` 37/37 全过）。 |
| `XBattleLogic`（`setup`／`end_battle`／`apply`／`end_turn`）、`XTianqiElements.after_apply`、`XZhenqi.menu` | 战斗主链与闭关入口（均守卫在 `XTianqiBrand.on(s)`／`XTianqiBrandRealm.daofa_on(s)` 下，无跨模式副作用） | `setup`/`end_battle` 仅在灵台道法开启时读写 `brand_daofa_tp`；`apply` 仅在天启道法开启时判护法替挡／分神替身／连击追击；`end_turn` 仅在涤尘开启时判清负态；`XTianqiElements.after_apply` 仅在映元开启时回 3% mmp；`XZhenqi.menu` 新增 4 个 `daofa_*` 路由全部经 `XTianqiBrandRealm.page` 分流，西游档零走入（云端整轮 916/916 全过）。 |

## 数值报告：逐种子分布（D271 五档 × 33 层 × 3 种子 × 3 模式同种子消融）

- **量数口径**：D271 五档基准队（X 寻常／A 艰险／B 九死／C 炼狱／D 证道），脚手架 `03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t681_3c_ablation.tscn`，`--floors=33 --teams=1 --seeds=1,2,3 --max-turns=25`（种子 1/2/3 依次对应 `war`/`famine`/`death`），按每位出战角色已立到的 `brand_realm` 合法配备 3C 境支与槽位 `[1, 3, 5]` 道法，三模式共用同队、同配装、同种子，纯切开关对照：
  - `all_off`：`DAOFA_ENABLED=false, LINKS_ENABLED=false`（3A 境底＋换伤支基线，且无原版道法泄漏）
  - `daofa_off`：`DAOFA_ENABLED=false, LINKS_ENABLED=true`（关 3C 道法本体、开境支联动）
  - `all_on`：`DAOFA_ENABLED=true, LINKS_ENABLED=true`（完整 3C：9 种道法＋全部境支联动）
- **剔除情况**：事件中止场 **0 场**（三态判：胜／负／超时／中止），全部 **45 场**（每模式 15 场）均计入统计（来源 D290）。
- **入仓原始数据**：
  - `00_项目管理/交付截图/luiluu_t681/ablation_all_on.json`
  - `00_项目管理/交付截图/luiluu_t681/ablation_daofa_off.json`
  - `00_项目管理/交付截图/luiluu_t681/ablation_all_off.json`

### 五档汇总（每模式 15 场，合计 45 场；中止 0 场，全部计入）

| 档位 | 模式 | 胜率 | 回合中位数（胜场中位） | 均值（最小～最大，SD） | 超时 | 中止剔除 |
| --- | --- | --- | --- | --- | --- | --- |
| 寻常（X） | `all_off` | 1/3 (33.3%) | 21（21） | 20.67（16～25，4.51） | 1 | 0（全部计入） |
| 寻常（X） | `daofa_off` | 2/3 (66.7%) | 18（18） | 16.00（12～18，3.46） | 0 | 0（全部计入） |
| 寻常（X） | `all_on` | 1/3 (33.3%) | 14（14） | 17.00（12～25，7.00） | 1 | 0（全部计入） |
| 艰险（A） | `all_off` | 1/3 (33.3%) | 14（20） | 15.67（13～20，3.79） | 0 | 0（全部计入） |
| 艰险（A） | `daofa_off` | 1/3 (33.3%) | 14（22） | 14.67（8～22，7.02） | 0 | 0（全部计入） |
| 艰险（A） | `all_on` | 1/3 (33.3%) | 14（19） | 13.67（8～19，5.51） | 0 | 0（全部计入） |
| 九死（B） | `all_off` | 2/3 (66.7%) | 13（14） | 11.00（5～15，5.29） | 0 | 0（全部计入） |
| 九死（B） | `daofa_off` | 2/3 (66.7%) | 8（11.5） | 9.33（5～15，5.13） | 0 | 0（全部计入） |
| 九死（B） | `all_on` | 2/3 (66.7%) | 5（5） | 5.00（5～5，0.00） | 0 | 0（全部计入） |
| 炼狱（C） | `all_off` | 3/3 (100.0%) | 8（8） | 6.67（4～8，2.31） | 0 | 0（全部计入） |
| 炼狱（C） | `daofa_off` | 3/3 (100.0%) | 6（6） | 6.33（4～9，2.52） | 0 | 0（全部计入） |
| 炼狱（C） | `all_on` | 3/3 (100.0%) | 5（5） | 4.33（2～6，2.08） | 0 | 0（全部计入） |
| 证道（D） | `all_off` | 3/3 (100.0%) | 2（2） | 1.67（1～2，0.58） | 0 | 0（全部计入） |
| 证道（D） | `daofa_off` | 3/3 (100.0%) | 2（2） | 1.67（1～2，0.58） | 0 | 0（全部计入） |
| 证道（D） | `all_on` | 3/3 (100.0%) | 2（2） | 1.67（1～2，0.58） | 0 | 0（全部计入） |

### 逐种子明细（45 场，0 剔除，全部计入）

| 档位 | 种子 | 线 | `all_off`（3A 基线） | `daofa_off`（开境支、关道法） | `all_on`（完整 3C） | 剔除没有、为什么 |
| --- | --- | --- | --- | --- | --- | --- |
| 寻常（X） | 1 | war | 负/16t | 负/12t | 负/12t | 无（全计入） |
| 寻常（X） | 2 | famine | 胜/21t | 胜/18t | 胜/14t | 无（全计入） |
| 寻常（X） | 3 | death | 超时/25t | 胜/18t | 超时/25t | 无（全计入） |
| 艰险（A） | 1 | war | 负/13t | 负/8t | 负/8t | 无（全计入） |
| 艰险（A） | 2 | famine | 胜/20t | 胜/22t | 胜/19t | 无（全计入） |
| 艰险（A） | 3 | death | 负/14t | 负/14t | 负/14t | 无（全计入） |
| 九死（B） | 1 | war | 胜/13t | 胜/8t | 胜/5t | 无（全计入） |
| 九死（B） | 2 | famine | 胜/15t | 胜/15t | 胜/5t | 无（全计入） |
| 九死（B） | 3 | death | 负/5t | 负/5t | 负/5t | 无（全计入） |
| 炼狱（C） | 1 | war | 胜/8t | 胜/6t | 胜/5t | 无（全计入） |
| 炼狱（C） | 2 | famine | 胜/4t | 胜/4t | 胜/2t | 无（全计入） |
| 炼狱（C） | 3 | death | 胜/8t | 胜/9t | 胜/6t | 无（全计入） |
| 证道（D） | 1 | war | 胜/2t | 胜/2t | 胜/2t | 无（全计入） |
| 证道（D） | 2 | famine | 胜/2t | 胜/2t | 胜/2t | 无（全计入） |
| 证道（D） | 3 | death | 胜/1t | 胜/1t | 胜/1t | 无（全计入） |

**全体 15 场有效样本汇总（0 剔除，全部计入）**：
- `all_off`：胜率 **10/15 (66.7%)**，回合中位数 **13.0**，均值 **11.13**（范围 1～25，SD 7.56）
- `daofa_off`：胜率 **11/15 (73.3%)**，回合中位数 **8.0**，均值 **9.60**（范围 1～22，SD 6.60）
- `all_on`：胜率 **10/15 (66.7%)**，回合中位数 **5.0**，均值 **8.33**（范围 1～25，SD 7.04）
- **消融结论**：全开 3C（`all_on`）相较 3A 基线（`all_off`）全体回合中位数由 **13.0 → 5.0**（−8.0 回合），相较仅开境支（`daofa_off`）由 **8.0 → 5.0**（−3.0 回合），其中立满逆命的 B 九死（13 → 8 → 5）与 C 炼狱（8 → 6 → 5）逐级提速最显著；低配 X 寻常 s2 胜场亦由 21t → 18t → 14t；高配 D 证道 2t 稳定无漂移；全程 0 崩溃、0 中止、无数值膨胀失控。

## 验证与云端整轮

- **本机静态与工具检查**：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：102 个脚本，1105 个函数都有（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py --base github/main`：1380 个 `.gd`，0 个问题（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：105 个天启篇脚本通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/回退开关覆盖.py`：退出码 0（0 新增缺口）
- **本机专项（单进程前台，`--headless --audio-driver Dummy`，临时 HOME，timeout 300）**：
  - `res://tests/xiyou_tianqi_t681_3c.tscn`：**60/60**
  - `res://tests/xiyou_tianqi_brand_realm.tscn`：**86/86**
  - `res://tests/xiyou_zhenqi_daofa.tscn`：**70/70**（西游档原版道法零改动）
  - `res://tests/xiyou_zhenqi_break.tscn`：**87/87**（西游档原版突破零改动）
  - `res://tests/xiyou_tianqi_runewords.tscn`：**46/46**
  - `res://tests/xiyou_tianqi_runeword_sigs.tscn`：**48/48**
  - `res://tests/xiyou_tianqi_rewards.tscn`：**81/81**
  - `res://tests/xiyou_tianqi_alien_affix.tscn`：**37/37**
  - `res://tests/xiyou_tianqi_elements.tscn`：**60/60**
- **云端整轮（`--mode full`）**：
  - 提交 `88aa81f885`（分支 `ci-full/luiluu/t681`，基准 `github/main`）：**916/916** 个场景、**16/16** 片全部通过（最长一片 23.5 分钟；偶发重跑通过 `xiyou_tianqi_ring_style.tscn`）。[云端整轮 run 48242825530](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48242825530)

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | 天启篇道法本体与回退隔离（`XTianqiBrandRealm.DAOFA_ENABLED`） | 原版无天启篇重做道法体系，闭关页直接挂载西游 9 种原版大额道法（+333% WPNM、−30% 护法等） | 天启篇新增 9 种重做道法本体与独立回退开关 `XTianqiBrandRealm.DAOFA_ENABLED`（默认 `true`），并在开关关闭且 `XTianqiBrand.on()` 时剥离原版大额道法被动与旧入口，防止回退时泄漏原版数值；西游档零改动 | 满足 3C 天启篇独立道法养成与可回退验收，同时确保回退状态消融口径干净 | 将 `XTianqiBrandRealm.DAOFA_ENABLED` 改为 `false` 关闭天启篇道法本体（西游档不受影响） | 小A | 保留 |

## 本分支提交

- `88aa81f88` T681（T013 3C）：天启篇道法本体＋剩余 10 条境支联动全接线（含 2K 劫印补接）与专项 60/60
- 后续提交：交付单 `00_项目管理/交付/luiluu_t681.md` 与 D271 五档三种子 45 场消融原始 JSON 入仓
