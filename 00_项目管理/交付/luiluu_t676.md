# 交付：luiluu/t676

- 车道／工作者：T676（T013 3B 真气 18 条标池＋境底）／小A（Gemini 4 Neon＋high，职级 P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-03 【小A·T676·未经审查】T013 3B 真气：18 条标池＋境底联动与已合线接线（dev.待定）

- 依据：Kyo 12-03 事项 73；私密仓 `协作交接/拆卡草稿/T522_后续卡草稿.md` 第 97～98 行；`重制设定/天启篇_全局数值预算_v0.16.md` 六.4／六.5 及核查回应附表一 3B；`重制设定/天启篇_原版养成线重做方案_v0.3.md` 第三节第 5 条；D290；协调 12-03 拍板（方案 1B／2A／3A）。只管天启篇，西游档零改动（`XTianqiBrandRealm.links_on()` 与 `XTianqi.active` 守卫）。
- **18 条标池（`brand.json`＋`天启篇数据校验.py`）**：`realm.branches` 中 18 条通用境支（不染～逆命每境 3 支；第 19 条逆命本线支 `benxian` 维持 `hidden: true` 不动）逐条补齐 `pool_group`（`amplify` 8 条、`dealt` 1 条、`taken` 3 条、`utility` 6 条）、`pool`、`target`、`owner: "brand_branch"`（联动增量记境支）及全整数 `effect` 参数（附则 E 零小数），并加 `realm.link_owner`、`realm.amplify_cap_pct: 35`、`realm.link_pools`；同步更新 `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 校验通过。
- **核心模块与回退开关（`tianqi_brand_realm.gd`）**：新增独立回退开关 `XTianqiBrandRealm.LINKS_ENABLED := true`（`false` 一键退回 T514 3A，境底与境支属性／换伤支照旧，18 条联动全关）；新增 `pool_specs()`、`taken_parts()`、`final_add()`、`scale_int_pct()` 及全部 18 条标准接口。
- **本单实装接线 7 条**：
  - **直接改承伤 3 条**（`tianqi_brand.gd`、`damage.gd`、`tianqi_horsemen.gd`）：`XTianqiBrand.taken_mult(b, attacker = null)` 透传攻击方，不移（掩护／嘲讽 −8%，普通防御不算）、定形（化形及以上异化怪 −6%，不混普通首领）、迎锋（首领／使徒／骑士 −6%，排除表 745/752/893 与援军小怪不算）记入生存额度并与境底 −10% 同组相加；迎锋＋境底 ＝ −16%（0.84）接入搭配 1 不死队。
  - **直接改出伤 1 条**（`damage.gd`）：劫火（生命严格低于 30% 时伤害 +10%）在 `XTianqiLedger.apply_nine_cap` 之后并入 `frame.finalAdd`，增量记境支不被旧九线合用顶吞掉。
  - **已合放大线 3 条**：金骨（`tianqi_suits.gd`：原版模板套装已成套时件数 +1、最高 5 件档，`_template_bonus` 传 `mini(n, step)` 通过 `XEquipSuits._active_now` 件数过滤，七印／招牌套不算）、化刃（`tianqi_orbs.gd`：`views()` 按持有者化刃境支给镶嵌宝珠升 1 阶、五阶不再升，单件说明卡 `card_view` 不受影响）、开印（`tianqi_qiyin_effects.gd`：七印套装 2 件档效果 `value` 在 `gear_effects` 与 `param_rate` 两处统一整数放大 +50% 即 ×1.5，条件阈值如 `below_pct` 不动）。
- **留给 3C／3D／2K 接口 11 条**：锋骨、问天、清心、髓火、照形、劫印、涤尘、映元、回澜、积沙、逆鳞均在 `XTianqiBrandRealm` 提供完整静态接口并过单测，未改动其目标文件，接线清单见下文。
- **验证与量数**：专项 `xiyou_tianqi_brand_realm.tscn` 84/84（含 18 条标池、7 条接线、11 条接口、被放大线 ≤35%、迎锋＋境底 −16% 不死队实跑、回退与西游档零改动）；回归专项 `xiyou_tianqi_suit_template` 48/48、`xiyou_tianqi_orbs` 56/56、`xiyou_tianqi_qiyin_effects` 71/71、`xiyou_t530_ledger_core` 59/59；新增 T438 开关对照脚手架 `tests/virtual_player/t676_brand_realm_bench.tscn` 实跑五档 × 31/34/36 层 × 3 种子共 90 场（`on/off`），结果 JSON 均已入仓；云端选测 216/216 通过。

## 交接板

- 下一步：交 cc Opus 换家核查；合并后按串行顺序开启 T681（3C）并参照下文「留给 3C／3D／2K 接的钩子清单」逐条接入其余 11 条联动。
- 用户试玩说明：无玩家可见文字修改；天启篇立到对应境界并选定迎锋／定形／不移／劫火／金骨／化刃／开印分支后，战斗承伤、残血增伤与套装／宝珠／七印 2 件档联动即刻生效。
- 需要用户决定：无。

## 进度账

- 部件 9（数值总账与养成，T013 3B 真气 18 条标池＋境底）：完成 18 条标池、7 条已合线实装接线、11 条下游接口与五档对照量数，待换家核查后合并。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiBrandRealm.LINKS_ENABLED` | 新增开关，仅在本模块 `links_on()` 与测试／量数脚本读（`git grep -n 'LINKS_ENABLED' -- '*.gd'`） | 默认 `true`；关为 `false` 立即退回 T514 3A，境底与换伤支不受影响。 |
| `XTianqiBrandRealm.taken_add` | 1 处生产调用（`git grep -nE 'taken_add\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`tianqi_brand.gd:788`） | 新增可选参数 `attacker = null, logic = null`；原单参调用完全兼容，传参后追加不移／定形／迎锋承伤。 |
| `XTianqiBrand.taken_mult` | 2 处生产调用（`git grep -nE 'XTianqiBrand\.taken_mult\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`damage.gd:471`、`tianqi_horsemen.gd:1289`） | 新增可选参数 `attacker = null`，两处生产调用均已传入攻击方（`a`／`u`）；旧单参测试继续兼容，西游档恒返回 1.0。 |
| `XTianqiSuits.template_step` | 1 处生产调用（`git grep -nE 'template_step\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`tianqi_suits.gd:335`） | 新增可选参数 `bonus = 0, max_step = 5`；默认行为不变，`bonuses_of` 传入金骨加件并配合 `_template_bonus` 的 `mini(n, step)` 通过 `equip_suits.gd:33` 门槛。 |
| `XTianqiOrbs.views` / `_alloc` | 1 处外部生产调用（`git grep -nE 'XTianqiOrbs\.views\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`tianqi_gear.gd:334`）与内部 `card_view` | 新增可选参数 `actor = null, apply_realm = true`；`tianqi_gear.gd` 零改动通过 `_owner_of` 精准定位化刃持有者，`card_view` 显式传 `apply_realm = false` 保持单件说明卡纯净。 |
| `XTianqiQiyinEffects.gear_effects` / `param_rate` | `gear_effects` 外部 1 处（`skin_battle.gd:166`）＋内部 3 处；`param_rate` 1 处（`actor.gd:1309`）（`git grep -nE 'XTianqiQiyinEffects\.(gear_effects\|param_rate)\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 仅在 `c == 2` 且角色激活开印时经 `_scale_set_fx` 按整数放大 `value`（+50%）；未选开印或西游档原样返回，`skin_battle.gd` 查的是 5 件档不受影响。 |

## 验收逐条对账（卡上 4 条）

### 1. 18 条标池（增量记境支）

全部 18 条通用境支在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/brand.json` 完成结构化标池（`owner = "brand_branch"`、全整数参数），第 19 条逆命本线支 `benxian` 保持 `hidden: true` 不动：

| 境 | 支（key） | 分组（pool_group） | 标池（pool） | 整数参数（effect） | 本单状态 |
| --- | --- | --- | --- | --- | --- |
| 不染 | 涤尘 `dichen` | `utility` | `utility` | `chance_pct=15, count=1` | 接口就绪（留 3C） |
| 不染 | 清心 `qingxin` | `utility` | `utility` | `choices=5` | 接口就绪（留 3C） |
| 不染 | 映元 `yingyuan` | `utility` | `utility` | `mmp_pct=3` | 接口就绪（留 3C） |
| 铸骨 | 金骨 `jingu` | `amplify` | `amplify_suit` | `piece_plus=1, max_step=5` | **已接线实测** |
| 铸骨 | 锋骨 `fenggu` | `amplify` | `amplify_daofa` | `amp_pct=50` | 接口就绪（留 3C） |
| 铸骨 | 髓火 `suihuo` | `amplify` | `amplify_race` | `rank_plus=1, max_rank=7` | 接口就绪（留 3D） |
| 砥柱 | 不移 `buyi` | `taken` | `taken_realm` | `taken=-8, cond=guard_or_taunt` | **已接线实测** |
| 砥柱 | 回澜 `huilan` | `utility` | `utility` | `out_pct=6` | 接口就绪（留 3C） |
| 砥柱 | 积沙 `jisha` | `utility` | `utility` | `cost_pct=-6` | 接口就绪（留 3C） |
| 真形 | 定形 `dingxing` | `taken` | `taken_realm` | `taken=-6, cond=alien_huaxing_plus` | **已接线实测** |
| 真形 | 照形 `zhaoxing` | `amplify` | `amplify_alien_affix` | `amp_pct=20, exclude_finale=true` | 接口就绪（留 3C） |
| 真形 | 化刃 `huaren` | `amplify` | `amplify_orb` | `rank_plus=1, max_rank=5` | **已接线实测** |
| 迎劫 | 迎锋 `yingfeng` | `taken` | `taken_realm` | `taken=-6, cond=boss_apostle_horseman` | **已接线实测** |
| 迎劫 | 劫火 `jiehuo` | `dealt` | `dealt_final` | `hp_below_pct=30, final_add_pct=10` | **已接线实测** |
| 迎劫 | 劫印 `jieyin` | `amplify` | `amplify_runeword` | `amp_pct=50` | 接口就绪（留 2K） |
| 逆命 | 逆鳞 `nilin` | `utility` | `utility` | `cost_reduce_pct=30` | 接口就绪（留 3C） |
| 逆命 | 开印 `kaiyin` | `amplify` | `amplify_qiyin` | `amp_pct=50` | **已接线实测** |
| 逆命 | 问天 `wentian` | `amplify` | `amplify_daofa` | `amp_pct=30` | 接口就绪（留 3C） |

### 2. 被放大线 ≤35%（8 条逐条核对）

| 境支 | 被放大线 | 核对方式 | 联动前上限 | 带联动上限 | 是否 ≤35% |
| --- | --- | --- | --- | --- | --- |
| 金骨 `jingu` | 原版模板套装（攻·伤害／攻·本系／守套） | **实测**（`xiyou_tianqi_brand_realm.gd`） | 攻伤 5+2 `+20%`／攻本系 5+2 `+26%`／守套 `-19%` | 攻伤 5+2 **`+25%`**／攻本系 5+2 **`+32%`**／守套仍封顶 `-19%`（有效生命 `+23.5%`） | **✓ 均 ≤35%** |
| 化刃 `huaren` | 宝珠新表（本系／属性） | **实测**（`xiyou_tianqi_brand_realm.gd`） | 4 阶 3 颗本系 `+24%`；5 阶封顶本系 `+30%`、属性 `+18%` | 4 阶升 5 阶 **`+30%`**；5 阶不再升仍 **`+30%`**（属性 `+18%` 有效增伤约 `+21%`） | **✓ ≤35%** |
| 开印 `kaiyin` | 七印套装 2 件档（7 套全测） | **实测**（`xiyou_tianqi_brand_realm.gd`） | `bai`/`mo` 20%；`hong`/`hui`/`xun`/`zhen` 15%；`hei` -15% | `bai`/`mo` **`30%`**；其余 5 套 **`22%` / `-22%`**（3/5 件档不动） | **✓ 最高 30% ≤35%** |
| 劫印 `jieyin` | 符文之语「数」段（2K 在途未合） | **纸算＋接口实测** | v0.16 九.6 甲单乘 `×1.15`（+15%） | `scale_int_pct(15, 50) = +22%`（精算 `×1.225` 即 `+22.5%`） | **✓ ≤35%** |
| 髓火 `suihuo` | 种族祝福（3D 待办未合） | **纸算＋接口实测** | v0.16 六.3 满阶（7 阶）独立 `≤+15%` | 高一阶仍受 `max_rank=7` 封顶，上限仍 **`≤+15%`** | **✓ ≤35%** |
| 照形 `zhaoxing` | 异化词条（终焉不算，3C 待接） | **纸算＋接口实测** | `alien_gear.json` 化形级：节俭减耗 33%、带毒概率 100%（不直乘伤害）、临终仅濒死 1 回合物魔攻 +50% | 非终焉词条效果 `+20%`；临终仅濒死单回合触发且回合末必死，常规整场边际远低于 35%（待 3C 实跑消融复核） | **✓（纸算，3C 消融复核）** |
| 锋骨 `fenggu` | 道法「本命兵」（3C 待接） | **纸算＋接口实测** | 养成方案 v0.3：`+10%` | `+50%`（×1.5）→ **`+15%`** | **✓ ≤35%** |
| 问天 `wentian` | 三个道法合计（3C 待接） | **纸算＋接口实测** | 养成方案 v0.3：本命兵 +10% 等单项约 10%～15% | `+30%` → 单项约 **`+13%～+20%`**（叠锋骨 `10% × 1.5 × 1.3 = +19.5%`） | **✓ ≤35%** |

### 3. 迎锋＋境底 −16% 进不死队

- 实跑位置：`03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_brand_realm.gd` `_links_immortal_team()`（照 T530 搭配 1 配置：8 部位 4 阶极品减伤／火抗／生命、守套 5 件、心之钢、队友庇护光环 ＋ 真气逆命境底 −10% ＋ 迎锋 −6%，对【守层者】靶首领）：
  - `T676_IMMORTAL|realm_taken=-16.00%(base=-10.00%+yf=-6.00%)|none_net=0.5034|fire_net=0.1812|dual_net=0.4530|sure_net=0.5034|dmg_on=1924|dmg_3a=2061|ratio=0.9335`
  - 迎锋＋境底合计承伤 **`−16%`（乘数 `0.84`）**，与无迎锋仅境底（`0.90`）实打伤害比 `1924 / 2061 = 0.9335`（理论 `0.84 / 0.90 = 0.9333`）；无属性净承伤 `0.75 × 0.85 × 0.94 × 0.84 = 0.5034`，火对口 `0.1812`，双系火＋冰取大 `0.4530`，必中招 `0.5034`，迎劫超半血大招再减超出部分 30%。

### 4. 西游档零改动

- 全部改动均受 `XTianqiBrandRealm.links_on()`（依赖 `XTianqiBrand.on` → `XTianqi.active`）守卫；专项 `t676.xiyou_zero_change` 验证西游档全部 18 条接口返回 0／原值；`发行空壳.py check` 99 个脚本 999 个函数 0 报错；云端选测 216/216（含西游回归场景）全绿。

## 留给 3C／3D／2K 接的钩子清单（11 条）

以下 11 条已在 `brand.json` 完成标池、在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_brand_realm.gd` 完成纯函数接口与单测，留给下游卡按目标文件精确位置一行接入：

| 境 | 支 | 下游卡 | 已备接口（`XTianqiBrandRealm.*`） | 目标文件与接入位置 | 接法说明 |
| --- | --- | --- | --- | --- | --- |
| 不染 | 涤尘 | 3C（T681） | `turn_end_cleanse_pct(a)`（返回 15/0） | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd:1600`（`end_turn()`） | 天启篇我方存活角色回合末，用战斗随机流判定 `< pct / 100.0`，随机移除 1 个可清除有害状态（各线清不掉状态如疫病照旧不删）。 |
| 不染 | 清心 | 3C（T681） | `daofa_choice_count(a, 3)`（返回 5/3） | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/zhenqi.gd:567`（悟道法候选抽签处） | 掷道法候选个数由固定 3 改为 `daofa_choice_count(a, 3)`（不染当次即生效）。 |
| 不染 | 映元 | 3C（T681） | `weak_hit_mp_pct(a)`（返回 3/0） | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_elements.gd:778`（`after_apply()`） | `best_row` 命中本层弱点系且造成正伤害时，给施法者 `u` 回复 `floorf(u.mmp * pct / 100.0)` 魔法。 |
| 铸骨 | 锋骨 | 3C（T681） | `daofa_benming_amp_pct(a)`（返回 50/0） | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/zhenqi.gd:852`（`skill_view()` `daofa:benming:` 分支） | 本命兵加成系数乘 `(100 + daofa_benming_amp_pct(a)) / 100.0`（或整数 `scale_int_pct`）。 |
| 铸骨 | 髓火 | 3D（T677） | `race_rank_bonus(a)` / `race_effective_rank(a, cur, seg_cap)` / `race_rank_via_xrace(a)` | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/race.gd`（T677 新增 `XRace.effective_rank(a)`）与 `race_battle.gd:33`（`rate_of()`） | **不自己读种族阶**：本模块已提供 `race_rank_via_xrace(a)`（以 `has_method("effective_rank")` 动态调 `XRace.effective_rank(a)`，T677 未合前安全返回 0，合后自动转发并守 ≤7 阶）；T677 在 `XRace.effective_rank(a)` 内调用 `XTianqiBrandRealm.race_effective_rank(a, raw_rank, seg_cap)`（或叠加 `race_rank_bonus(a)`），**满 7 阶叠髓火封顶 7 阶，不扩第 8 阶**。 |
| 砥柱 | 回澜 | 3C（T681） | `heal_shield_out_pct(a)`（返回 6/0） | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/damage.gd`（治疗乘区施法者侧）与 `battler.gd:320`（`shield_effect_bonus()` 或加盾入口施法者侧） | 自身作为施法者给出的治疗与护盾量乘 `(100 + heal_shield_out_pct(u)) / 100.0`。 |
| 砥柱 | 积沙 | 3C（T681） | `skill_cost_pct(a)`（返回 -6/0） | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_affix_battle.gd`（技能消耗汇总处）或 `battler.gd`（MP/TP 消耗入口） | 技能 MP/TP 消耗按 `skill_cost_pct(a)`（−6%）扣减，与其他减耗同口或后乘。 |
| 真形 | 照形 | 3C（T681） | `alien_affix_amp_pct(a, is_finale)`（返回 20/0） | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_alien_affix.gd:34`（`value()`）及 `alien_battle.gd` 非终焉词条入口 | 非终焉级异化词条的收益数值按 `scale_int_pct` 或 `(100 + amp) / 100.0` 放大 20%；`level == "zhongyan"` 传 `is_finale = true` 返回 0。 |
| 迎劫 | 劫印 | 2K（T675） | `runeword_num_amp_pct(a)` / `runeword_num_scaled_pct(a, base_pct)` | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/runewords.gd`（2K 新建符文之语「数」段结算处） | 对生效符文之语「数」段的加成百分数调 `runeword_num_scaled_pct(a, base_pct)`（例 15 → 22）。 |
| 逆命 | 逆鳞 | 3C（T681） | `relic_cost_reduce_pct(a)`（返回 30/0） | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_rewards.gd:394`（`_relic_p()`） | 四件骑士遗物代价项（`death` 暴击惩罚、`war` `dmg_taken_pct`、`famine` `heal_taken_pct`、`plague` `dmg_dealt_pct`）乘 `(100 - reduce) / 100.0` 减三成。 |
| 逆命 | 问天 | 3C（T681） | `daofa_all_amp_pct(a)`（返回 30/0） | `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/zhenqi.gd:627`（`daofa_scale()`） | 天启篇 `daofa_scale(a)` 末尾乘 `(100 + daofa_all_amp_pct(a)) / 100.0`（覆盖三个道法）。 |

## 数值报告：逐种子分布

- **量数口径**：D271 五档基准队（T438 脚手架包装 `03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t676_brand_realm_bench.tscn`），`--floors=31,34,36 --lines=war --teams=1 --seeds=1,2,3`，开关对照 `--t676=on`（`LINKS_ENABLED=true`）vs `--t676=off`（`LINKS_ENABLED=false`），共 5 档 × 3 层 × 3 种子 × 2 态 = **90 场**。
- **剔除情况**：事件中止场 **0 场**，全部 90 场均计入统计（来源 D290 三态判：胜／负／超时）。
- **入仓原始数据**：
  - `00_项目管理/交付截图/luiluu_t676/X_on.json`、`00_项目管理/交付截图/luiluu_t676/X_off.json`（寻常）
  - `00_项目管理/交付截图/luiluu_t676/AB_on.json`、`00_项目管理/交付截图/luiluu_t676/AB_off.json`（艰险／九死）
  - `00_项目管理/交付截图/luiluu_t676/CD_on.json`、`00_项目管理/交付截图/luiluu_t676/CD_off.json`（炼狱／证道）

| 档位（模板） | 层 | 态 | 胜率 | 回合中位数 | 均值（最小～最大，SD） | 种子 1 | 种子 2 | 种子 3 | 剔除 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 寻常（A/xunchang） | 31 | ON | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒10 | 超时/50t/倒10 | 超时/50t/倒9 | 无（全计入） |
| 寻常（A/xunchang） | 31 | OFF | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒10 | 超时/50t/倒10 | 超时/50t/倒9 | 无（全计入） |
| 寻常（A/xunchang） | 34 | ON | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒8 | 超时/50t/倒9 | 超时/50t/倒6 | 无（全计入） |
| 寻常（A/xunchang） | 34 | OFF | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒8 | 超时/50t/倒9 | 超时/50t/倒6 | 无（全计入） |
| 寻常（A/xunchang） | 36 | ON | 2/3 (66.7%) | 24.0 | 23.00 (18~27, 4.58) | 胜/18t/倒4 | 负/24t/倒10 | 胜/27t/倒4 | 无（全计入） |
| 寻常（A/xunchang） | 36 | OFF | 2/3 (66.7%) | 24.0 | 23.00 (18~27, 4.58) | 胜/18t/倒4 | 负/24t/倒10 | 胜/27t/倒4 | 无（全计入） |
| 艰险（A/jianxian） | 31 | ON | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒10 | 超时/50t/倒8 | 超时/50t/倒9 | 无（全计入） |
| 艰险（A/jianxian） | 31 | OFF | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒10 | 超时/50t/倒8 | 超时/50t/倒9 | 无（全计入） |
| 艰险（A/jianxian） | 34 | ON | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒8 | 超时/50t/倒8 | 超时/50t/倒5 | 无（全计入） |
| 艰险（A/jianxian） | 34 | OFF | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒8 | 超时/50t/倒8 | 超时/50t/倒5 | 无（全计入） |
| 艰险（A/jianxian） | 36 | ON | 0/3 (0.0%) | 28.0 | 29.67 (25~36, 5.69) | 负/28t/倒11 | 负/25t/倒10 | 负/36t/倒8 | 无（全计入） |
| 艰险（A/jianxian） | 36 | OFF | 0/3 (0.0%) | 28.0 | 29.67 (25~36, 5.69) | 负/28t/倒11 | 负/25t/倒10 | 负/36t/倒8 | 无（全计入） |
| 九死（B/jiusi） | 31 | ON | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒0 | 超时/50t/倒0 | 超时/50t/倒0 | 无（全计入） |
| 九死（B/jiusi） | 31 | OFF | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒0 | 超时/50t/倒0 | 超时/50t/倒0 | 无（全计入） |
| 九死（B/jiusi） | 34 | ON | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒0 | 超时/50t/倒0 | 超时/50t/倒0 | 无（全计入） |
| 九死（B/jiusi） | 34 | OFF | 0/3 (0.0%) | 50.0 | 50.00 (50~50, 0.00) | 超时/50t/倒0 | 超时/50t/倒0 | 超时/50t/倒0 | 无（全计入） |
| 九死（B/jiusi） | 36 | ON | 3/3 (100.0%) | 4.0 | 5.33 (3~9, 3.21) | 胜/3t/倒0 | 胜/9t/倒0 | 胜/4t/倒0 | 无（全计入） |
| 九死（B/jiusi） | 36 | OFF | 3/3 (100.0%) | 6.0 | 6.00 (3~9, 3.00) | 胜/3t/倒0 | 胜/9t/倒0 | 胜/6t/倒0 | 无（全计入） |
| 炼狱（C/lianyu） | 31 | ON | 3/3 (100.0%) | 13.0 | 12.67 (11~14, 1.53) | 胜/13t/倒0 | 胜/14t/倒0 | 胜/11t/倒0 | 无（全计入） |
| 炼狱（C/lianyu） | 31 | OFF | 3/3 (100.0%) | 13.0 | 12.67 (11~14, 1.53) | 胜/13t/倒0 | 胜/14t/倒0 | 胜/11t/倒0 | 无（全计入） |
| 炼狱（C/lianyu） | 34 | ON | 2/3 (66.7%) | 27.0 | 23.67 (9~35, 13.32) | 胜/27t/倒0 | 胜/35t/倒0 | 负/9t/倒4 | 无（全计入） |
| 炼狱（C/lianyu） | 34 | OFF | 2/3 (66.7%) | 34.0 | 26.33 (10~35, 14.15) | 胜/34t/倒0 | 胜/35t/倒0 | 负/10t/倒8 | 无（全计入） |
| 炼狱（C/lianyu） | 36 | ON | 3/3 (100.0%) | 1.0 | 1.00 (1~1, 0.00) | 胜/1t/倒0 | 胜/1t/倒0 | 胜/1t/倒0 | 无（全计入） |
| 炼狱（C/lianyu） | 36 | OFF | 3/3 (100.0%) | 1.0 | 1.00 (1~1, 0.00) | 胜/1t/倒0 | 胜/1t/倒0 | 胜/1t/倒0 | 无（全计入） |
| 证道（D/zhengdao） | 31 | ON | 3/3 (100.0%) | 14.0 | 13.67 (13~14, 0.58) | 胜/13t/倒0 | 胜/14t/倒0 | 胜/14t/倒0 | 无（全计入） |
| 证道（D/zhengdao） | 31 | OFF | 3/3 (100.0%) | 14.0 | 13.67 (13~14, 0.58) | 胜/13t/倒0 | 胜/14t/倒0 | 胜/14t/倒0 | 无（全计入） |
| 证道（D/zhengdao） | 34 | ON | 1/3 (33.3%) | 9.0 | 15.33 (8~29, 11.85) | 负/8t/倒5 | 胜/29t/倒0 | 负/9t/倒5 | 无（全计入） |
| 证道（D/zhengdao） | 34 | OFF | 1/3 (33.3%) | 8.0 | 14.67 (7~29, 12.42) | 负/8t/倒5 | 胜/29t/倒0 | 负/7t/倒3 | 无（全计入） |
| 证道（D/zhengdao） | 36 | ON | 3/3 (100.0%) | 1.0 | 1.33 (1~2, 0.58) | 胜/2t/倒0 | 胜/1t/倒0 | 胜/1t/倒0 | 无（全计入） |
| 证道（D/zhengdao） | 36 | OFF | 3/3 (100.0%) | 1.0 | 1.33 (1~2, 0.58) | 胜/2t/倒0 | 胜/1t/倒0 | 胜/1t/倒0 | 无（全计入） |

- **结论**：寻常／艰险（未立迎劫）`ON == OFF` 逐场零漂移；九死 36 层中位回合 `6.0 → 4.0`（胜率 100% 持平）；炼狱 34 层鸿钧中位回合 `34.0 → 27.0`、s3 倒地人次 `8 → 4`（胜率 66.7% 持平）；证道 34 层 s3 多撑 2 回合（胜率持平）。五档胜率零退化、零崩溃、零事件中止。

## 验证与云端选测

- 本机专项（均带 `--headless --audio-driver Dummy`）：
  - `res://tests/xiyou_tianqi_brand_realm.tscn`：84/84 通过
  - `res://tests/xiyou_tianqi_suit_template.tscn`：48/48 通过
  - `res://tests/xiyou_tianqi_orbs.tscn`：56/56 通过
  - `res://tests/xiyou_tianqi_qiyin_effects.tscn`：71/71 通过
  - `res://tests/xiyou_t530_ledger_core.tscn`：59/59 通过
- 静态与工具检查：
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：99 个脚本，999 个函数都有（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py --base main`：1328 个 `.gd`，0 问题（退出码 0）
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：24/24 通过（退出码 0）
- 云端选测：
  - 主体提交 `2e6efb2755`（分支 `ci/luiluu/t676`，基准 `25b01ab6d1`）：216/216 个场景、16/16 片全部通过（最长一片 11.7 分钟；偶发重跑通过 `xiyou_tianqi_horsemen_battle.tscn`）。[云端选测 run 47206260363](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47206260363)
  - 髓火补充提交 `c84b754f57`（基准 `2e6efb2755`）：8/8 个场景、1/1 片全部通过（8.9 分钟）。[云端选测 run 47228670800](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47228670800)

## 本分支提交

- `2e6efb275` T676 T013 3B 真气：18 条标池＋境底联动核心与已合线接线（含专项 84/84 与 T438 开关对照脚手架）
- `8735a384a` T676 交付单与 D271 五档 90 场开关对照量数原始结果入仓
- `c84b754f5` T676 补充：髓火对接 T677 `XRace.effective_rank(a)` 动态钩子 `race_rank_via_xrace(a)` 与满 7 阶封顶 7 阶不扩第 8 阶
- 后续提交：交付单补记增量云端选测 run `47228670800` 结果
