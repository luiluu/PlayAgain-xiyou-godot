# 交付：luiluu/t996

- 车道／工作者：T996 启封开场压制类 buff 拆除与折算／小A（gemini-4-neon-high）
- 状态：可合并
- 基线：`main` `dev.1117`（`729a94240`）

## 一、分段总览与改动说明

本单按六个干净分段完成启封（天启篇）开场／常驻纯数值压制拆除与怪物属性折算，西游档逐字节零改动：

1. **第一段（`0b56ae5d4`）— A1 去掉天启注视压制**：`balance_table.json` `combat_rules.base_damage` `0.5→1.0`、`enemy_hp_pct` `40→80`；状态页与伤害明细在 `base_damage=1.0` 时整行移除「天启注视」不留空行，烙印页改直写「伤害 +N%」；折齐未走 `steal_mult` 的 6 处我方按伤回血、误伤队友倍率与 4 处对敌直伤。
2. **第二段（`a9b643269`）— A2 清零未生效 `agi_rate`**：核实实机战斗我方 `XActor.param_cache_on` 恒为 `false`、`agi_rate=-0.2` 从未生效；`combat_rules.agi_rate` 清 `0.0`，敌人敏捷不动；删向导中「，战斗中敏捷能力倍率×0.8」文案。
3. **第三段（`6ae6c8425`）— E1 拆除轮回困难 `8111/1460`**：新增 `modes/xiyou/core/tianqi_opening_fold.gd` 与机器可读折算表 `modes/xiyou/tianqi_data/opening_fold_table.json`；减伤 50% 折血 ×2（敌人绝对回血按 `hp_dr_mult` 同缩），附伤 `(atk+mat)/段` 按常用招权重×段数加权折进攻并按原单招峰值封顶（156 招封顶留痕在表内）；豁免 `270` 秃头男与 `826` 木桩。
4. **第四段（`3e719bc31`）— A5 全关启封漏网领域**：启封全战（除 `270`、`826`）关停 `CE 1396/1397/1398/1399/1400/1404` 与强制 `6067~6071`，保留开头 `334` 回满；只折怪侧减伤（`1103/1107` ÷0.8、`1104/1108` ÷0.7）与全属性 +1（×1.25），不折我方被压部分。
5. **第五段（`a84694bac`）— A3/A4/E2/E3/E4**：
   - A3：拦 `3812/3813/3814`（及 `692/693`，含 `668` 虚脱主席），`692` 折血 ×1.25 攻 ×1.10、`693` 折血 ×1.40 攻 ×1.15；
   - A4：拦深渊魔气 `186`，折血 ×1.45；
   - E2：拦破阵正常模式 `1053`（纯 `MHP×0.95`），折血 ×0.95（`hp_dr=1.0`）；
   - E3：在 `POZHEN_OFF` 且未开 `POZHEN_BY_TYPE` 时拦空壳 `1047/1048`（含 `CE 1395`）；
   - E4：拦引路人 `794` 终焉\*永恒 `1115`，折血 ÷0.75（`826` 木桩豁免）；
   - `opening_fold_table.json` 全量 410 条，表头与运行时均兼容 T993 `e.foe_line` 与 `meta tq_enemy_line_final` 跳过折算。
6. **第六段（`9621a3e34`）— E5 拆启封仓库难度倍率 `DCultyL3` ×2**：
   - 新增独立开关 `XTianqiOpeningFold.E5_NO_WAREHOUSE = true`，启封下 `XEnemy._warehouse_rate` 返回 `1.0`（西游档保持 `2.0` 不动）；
   - 怪双承伤 `pdr/mdr` `2→1`、受疗 `rec` `2→1`、回合末正再生 `hrg` 回到 1 倍；
   - 攻、魔攻、双防、敏捷、幸运（及 MP）将 ×2 写入最终值（`XTianqiCombat.enemy_rates`、四骑士/援军/混子小弟/生存战、`XTianqiGojoTrial` 影子），不再现场乘；
   - 怪最大生命同步 ÷2：普通/楼层/七印里副本/四骑士/五条悟影子随去掉 ×2 自动 ÷2；按 `mhp_raw()` 锚定血量的守层者/鸿钧（`guardian_rework.gd:372`）、心魔（`guardian_rework.gd:709`）、七首之龙（`tianqi_qiyin_dragon_run.gd:405,425`）同步乘 `warehouse_hp_mult`（0.5）。

## 二、第六段专项对照清单

### 2.1 怪回血前后对照表（拆 `rec`/`hrg` 仓库倍率 2→1）

| 类别 | 怪物 / 敌群 | 技能或机制 | 拆前（E5=关，rec=2.0） | 拆后（E5=开，rec=1.0） | 变化说明 |
| --- | --- | --- | --- | --- | --- |
| 技能回血 | 17F 守层者·妖精公主（173） | 906 治愈之歌（40%+100000） | 14.0% → 96.0%（+82.0%） | 14.0% → 55.0%（+41.0%） | 受疗 ×2 放大去掉，回到 1 倍 |
| 技能回血 | 3F 守层者·训练官（8） | 135 次级治疗术 | 30.0% → 74.0%（+44.0%） | 30.0% → 52.0%（+22.0%） | 减半回 1 倍 |
| 技能回血 | 5F 守层者·幽灵公主（28） | 135 次级治疗术 | 30.0% → 74.0%（+44.0%） | 30.0% → 52.0%（+22.0%） | 减半回 1 倍 |
| 技能回血 | 6F 守层者·魔剑菲利（39） | 335 魔力愈合 | 30.0% → 100.0%（+70.0%） | 30.0% → 100.0%（+70.0%） | 原溢满仍回满 |
| 技能回血 | 13F 守层者·圣骑士瑟伦（111） | 680 圣光术 | 30.0% → 94.7%（+64.7%） | 30.0% → 57.4%（+27.4%） | 去掉受疗放大 |
| 技能回血 | 10F 前所未见·酋长血蹄（68） | 482 先祖之力 | 30.0% → 59.9%（+30.0%） | 30.0% → 44.9%（+14.9%） | 减半回 1 倍 |
| 技能回血 | 15F 北风女妖（103） | 631 治愈之歌 | 30.0% → 43.8%（+18.8%） | 30.0% → 37.5%（+12.5%） | 去掉受疗放大 |
| 技能回血 | 20F 首领·古龙普拉顿（221） | 1040 屏障术 | 30.0% → 32.0%（+2.0%） | 30.0% → 31.0%（+1.0%） | 减半回 1 倍 |
| 技能回血 | 牛马王（261） | 1301 屏障术 | 30.0% → 32.0%（+2.0%） | 30.0% → 31.0%（+1.0%） | 减半回 1 倍 |
| 回合末正再生 | 深渊未知存在·暗悟空（470） | `hrg=0.10` | 10.0% → 50.0%（+40.0%） | 10.0% → 20.0%（+10.0%） | `hrg×rec` 从 ×4 回 ×1 |
| 回合末正再生 | 深渊未知存在·图斯之剑（584） | `hrg=0.18` | 10.0% → 82.0%（+72.0%） | 10.0% → 28.0%（+18.0%） | 从 ×4 回 ×1 |
| 回合末正再生 | 深渊被封印者·碧眼虎王（348） | `hrg=0.05` | 10.0% → 30.0%（+20.0%） | 10.0% → 15.0%（+5.0%） | 从 ×4 回 ×1 |
| 回合末正再生 | 守护者·时之恶魔（125） | `hrg=0.50` | 10.0% → 100.0%（+90.0%） | 10.0% → 60.0%（+50.0%） | 从 ×4 回 ×1 |
| 回合末正再生 | 守护者·龙之祖（126） | `hrg=0.40` | 10.0% → 100.0%（+90.0%） | 10.0% → 50.0%（+40.0%） | 从 ×4 回 ×1 |
| 回合末正再生 | 终焉恐惧·引路人（794） | `hrg=0.35` | 10.0% → 100.0%（+90.0%） | 10.0% → 45.0%（+35.0%） | 从 ×4 回 ×1 |
| 回合末正再生 | DOTABOSS·肉山（2029） | `hrg=0.33` | 10.0% → 100.0%（+90.0%） | 10.0% → 43.0%（+33.0%） | 从 ×4 回 ×1 |
| 回合末正再生 | 死神觉醒·友哈巴赫（2013） | `hrg=5.00` | 10.0% → 100.0%（+90.0%） | 10.0% → 100.0%（+90.0%） | 基础 `hrg` 已 ≥100% |
| 骑士证道回血 | 证道骑士·战争／死亡（30） | `_zd_regen` | 50.0% → 51.5% / 52.0% | 50.0% → 51.5% / 52.0% | 保持表比例不变 |

### 2.2 随血量 ÷2 同步折算的绝对值扣血／回血／反弹／吸取清单

| 类别 | 代码位置 | 折算口径与理由 |
| --- | --- | --- |
| 敌人总缩放 `enemy_unit` | `modes/xiyou/core/tianqi_no_x6.gd:60` | 乘 `XTianqiOpeningFold.warehouse_hp_mult(s)`（0.5）；联动 `flat_unit`（固定减伤）、`steal_mult`（词条吸血、七印怜悯按伤回血）、`dealt_scale`（YEP 吸血、吸取 `drain_gain`、智能 AI 估伤）、`program_hp`（16 条状态脚本绝对扣血/回血）、`heal_scale`（普通/守层/深渊/七印敌人绝对回血、元素吸收、敌对敌） |
| 骑士／五条悟影子绝对回血 | `modes/xiyou/core/tianqi_no_x6.gd:99` | `heal_scale` 骑士/影子分支乘 `warehouse_hp_mult()`（0.5），与血量 ÷2 同步 |
| 绕过 `XDamage` 的直伤与反伤 `scale_direct` | `modes/xiyou/core/tianqi_no_x6.gd:165-182` | `gaze=true`（状态脚本、启灵、七印瘟疫/审判，不吃怪 `pdr`）乘 `hp_unit * warehouse_hp_mult`；`gaze=false`（反伤 `tianqi_skills.gd:2063`）走 `enemy_unit`；敌对敌支按 `(K/0.5)*warehouse_hp_mult` 对齐 |
| 6 处未走 `steal_mult` 的我方按伤回血与误伤 | `modes/xiyou/core/tianqi_no_x6.gd:187-197`、`tianqi_combat.gd:131` | 打敌（芙空/咩咩子/里德/赤狐/嫦娥/寄生）按净伤害倍率 `(K/0.5)*warehouse_hp_mult`（终态 1.0，不折半）；误伤队友传 `t=b`（`t is XActor`）不吃怪 `pdr`，仍按 `0.5/K=0.5` 折回 |
| 4 处未走 `XDamage/scale_direct` 的对敌直伤 | `modes/xiyou/core/tianqi_no_x6.gd:201-206`（接 `battle_logic.gd:3442`、`ext_dot.gd:91,118`、`action_sequence.gd:618`、`formula_execution.gd:172`） | 按敌人净血量倍率 `(K/0.5)*warehouse_hp_mult`（终态 1.0，随血量 ÷2 同步回原值） |
| 死亡骑士圣水加血 | `modes/xiyou/core/tianqi_horsemen.gd:1158` | `u.hp += plus * XTianqiOpeningFold.warehouse_hp_mult()`，与 `u.mhp` 同步 ÷2 |

### 2.3 与 T993（敌人统一线生效层）和 T992（量基准靶子）对齐说明

- **T993（分支 `luiluu/t993`）合批需对齐处**：
  1. `modes/xiyou/core/enemy.gd:305`（`_param_raw`）与 `enemy.gd:516`（`param_unclamped`）：T993 原用 `native if line else roundf(native * warehouse_rate())` 退掉六围那半仓库 ×2。本单拆完 E5 后启封 `warehouse_rate()` 恒返回 `1.0`，该特判已无须再退（保留也不叠两遍，可直接简化为 `roundf(native * warehouse_rate())`）；合批后注意不要再往已写最终值的怪叠乘 `enemy_rates` 的 `fw`。
  2. `modes/xiyou/core/enemy.gd:286`（`param(0)` 与 `param(i)`）：统一线标记怪（`XTianqiEnemyLine.applied(e)` / `e.foe_line` 非空）已由 `XTianqiOpeningFold._is_unified_final(e)` 自动跳过 `opening_fold_table.json`（用 `e.get("foe_line")` 兼容），不会叠两遍。
  3. `modes/xiyou/core/tianqi_enemy_line.gd:2351`（`_write` 计算 `raw_hp`）：`var raw_hp = float(base[0]) * float(own[0]) * e.warehouse_rate() / shrink`；拆完 E5 后 `e.warehouse_rate()` 变为 `1.0`，`raw_hp` 同步减半。重新铺 `enemy_line.json` 时，若 `targets` 里的 `mhp` 已按 `pdr 2→1` 同步 ÷2，则 `heal_k = vals[0] / raw_hp` 与原口径一致且受疗 `rec 2→1` 生效；若 `targets.mhp` 沿用旧 2 倍承伤口径，需除以 2 才不会放大回血。
  4. `modes/xiyou/tianqi_data/enemy_line.json`：`dr_states` / `addon_states` 中的 `1460` 已在启封整条移除，待本单合入后 T993/T994 铺数时可清空 `1460` 段。
- **T992（分支 `luiluu/t992`）量基准靶子对齐**：
  1. `tests/virtual_player/base_line_mode.gd:206`（`check_dummy`）：`absf(float(e.sparam(i)) - e.warehouse_rate()) > 1e-9` — 拆完 E5 后启封 `e.warehouse_rate()` 自动返回 `1.0`，靶子承伤变为 `1.0`，断言自动通过；仅第 6 行与第 205 行注释中「现为 2 倍承伤」需顺手更新为「已拆至 1 倍承伤」。
  2. `tests/virtual_player/base_line_mode.gd:319-320`（`foe_take()`）：T992 最新提交（`c74966ea0`）已改为现场建一只 `XEnemy` 读 `.sparam(6)`，拆完 E5 后 `freeze.foe_take` 自动变为 `1.0`，无需改代码（若按旧提交 `e1578fbad` 硬读 `Star_Warehouse DCL3` 则必须改为读 `sparam(6)`）。

## 三、三档峰值区间（供重量用）

| 档位 | 原口径（K=0.5，怪承伤 2.0，净 1.0×） | 仅去天启注视（K=1.0，怪承伤 2.0，净 2.0×） | 本单终态（K=1.0 ＋ E5 怪承伤 1.0，净 1.0×） |
| --- | --- | --- | --- |
| 超强者 | 252～348 万（中点 300 万） | 504～696 万（中点 600 万） | **252～348 万（中点 300 万）** |
| 强者 | 149～225 万（中点 187 万） | 298～450 万（中点 374 万） | **149～225 万（中点 187 万）** |
| 弱者 | 75～125 万（中点 100 万） | 150～250 万（中点 200 万） | **75～125 万（中点 100 万）** |
| 超强÷弱 | 2.5～3.5 倍 | 2.5～3.5 倍 | **2.5～3.5 倍** |

说明：原派单写「伤害显示变成两倍」是在追加第六段 E5 前；追加第六段拆掉怪 2 倍承伤后，第一段 `K 0.5→1.0`（×2）与第六段 `pdr/mdr 2→1`（÷2）对物理/魔法伤害净倍率回到 `1.0×`，因此终态三档峰值区间保持原 D148 数值不变（仅关闭 E5 时为 2× 区间）。

## 四、终验结果

### 4.1 30 场同种子对照（覆盖楼层小怪 6、守层者 7、骑士 4、深渊 4、五条悟试炼 2、心魔 3、七印副本 2、特殊首领 2）

- **第一段天启注视独立对照（`0b56ae5d4`）**：30/30 胜负与回合一致，1968/1968 击伤害占比逐位等价（误差 ≤ 1）。
- **第六段 E5 独立对照（B5 vs B6，30 场）**：**30/30 胜负与回合完全一致**；守层者 7/7、四骑士 4/4、五条悟试炼 2/2、心魔 3/3、七印白印 1/1、七首之龙 1/1、引路人/830 2/2、mob_f30 1/1、深渊 3/4 全部 `bad=0`（`max_rd <= 0.000929`）；`abyss_sealed_344` 仅 1 击舍入差 7 点（`max_rd=0.000003`）；`mob_f1/f5/f10/f15/f20` 为 1～59 血极小血量溢伤 1 回合秒杀，胜负与回合 100% 一致。
- **全单终态对照（B0 `dev.1117` vs B6 终态，30 场）**：
  - 不带 E1/A3/A4/A5/E4 折算的 **16 场**（楼层小怪 6、四骑士 4、五条悟试炼 2、心魔 3、七首之龙 1）：**16/16 胜负与回合完全一致，`bad=0`，`max_rd=0.000000`**（极小血 20 血 mob 取整差 1 点）。
  - 带开场压制拆除近似折算的 **14 场**（守层者 7、深渊 4、七印白印 1、引路人 794、超级 Boos 830）：**14/14 胜负一致**，其中 3 场同回合、11 场回合数因拆除 E1（1460 附伤加权折攻并封顶）、A5（不再砍我方 75% 属性）、A3/A4（深渊 692/693/186 近似折血攻）、E4（引路人 1115）与 E5 怪减回血而按设计预期变化。

### 4.2 西游档逐字节零改动

- 跑 `tests/virtual_player/xiyou_all_same_seed.tscn`（175 角色全员普攻+技能+挨打）：
  - 改前基线 `west_before.jsonl` sha256：`31dd044960a1f4da687a6f194278e58b33dfdc913007d1bb21bdb373e995bf3a`
  - 改后实跑 `west_after.jsonl` sha256：`31dd044960a1f4da687a6f194278e58b33dfdc913007d1bb21bdb373e995bf3a`
  - 逐字节零差异（`cmp` 退出码 0）。

### 4.3 6 张实机截图（均已人工目视核验无空行、无裁切）

- 状态页：`00_项目管理/归档/交付截图/T996/status_1280x720.png`、`00_项目管理/归档/交付截图/T996/status_1600x720.png`
- 伤害明细（加成与抗性·其他加成）：`00_项目管理/归档/交付截图/T996/damage_detail_1280x720.png`、`00_项目管理/归档/交付截图/T996/damage_detail_1600x720.png`（确认「天启注视」行已整行移除，第一行直接为「爆伤加成」，不留空行）
- 烙印页：`00_项目管理/归档/交付截图/T996/brand_1280x720.png`、`00_项目管理/归档/交付截图/T996/brand_1600x720.png`（确认直写「伤害 +N%」，无「压制越轻」与「天启注视」行）

### 4.4 专项测试与校验

- 专项：`tests/xiyou_t996_opening_fold.tscn` **66/66**（覆盖 A1~A5、E1~E5、独立开关回退、豁免 270/826、统一线标记跳过、17F 妖精公主治愈之歌、西游档不动）
- 直接相关回归（全部单槽实跑通过）：
  - `tests/xiyou_tianqi_phase4.tscn` 185/185
  - `tests/xiyou_tianqi_no_x6.tscn` 39/39（已同步更新 2 条 E1 折算断言）
  - `tests/xiyou_tianqi_horsemen.tscn` 96/96
  - `tests/xiyou_gojo_trials.tscn` 163/163（已同步更新 1 条 `enemy_hp_pct==80` 断言）
  - `tests/xiyou_tianqi_xinmo_align.tscn` 54/54（已同步更新 7 条 E1/A5/E5 对齐断言）
  - `tests/xiyou_tianqi_ma_spar.tscn` 101/101
  - `tests/xiyou_t889_resist.tscn` 72/72
  - `tests/xiyou_tianqi_enemy_cev.tscn` 140/140（已同步更新 7 条启封 `warehouse_rate==1.0` 断言，西游档保持 2.0）
  - `tests/xiyou_tianqi_heal_rec.tscn` 215/215（已同步更新 1 条 `warehouse_rate==1.0` 断言）
  - `tests/xiyou_guardian_burn_regen.tscn` 48/48（已同步更新 3 条启封 `warehouse_rate==1.0` 与正再生回 1 倍断言）
  - 第一/二段已跑通过：`xiyou_t830_c5_ui_char_pity` 184/184、`xiyou_tianqi_weak_c2b` 211/211、`xiyou_tianqi_reid` 205/205、`xiyou_tianqi_ledger` 86/86、`xiyou_tianqi_no_diff_passive` 176/176、`xiyou_tianqi_hall` 137/137
- 静态与数据校验：`天启篇数据校验.py` 全部通过、`测试天启篇数据校验.py` 341/341 OK、`发行空壳.py check` 退出码 0、`测试发行空壳.py` 34/34 OK、`回退开关覆盖.py` 退出码 0。
- **云端选测**：没跑云端（留给合批）——因改动触及 `battle_logic.gd`、`damage.gd`、`enemy.gd`，`选测.py` 算出 540+ 场景，超过公共规矩 v1.13 的 60 场上限，留给合批整套跑。

## 变更记录草稿

## 2026-12-30 【小A·未经审查】T996 拆除启封开场压制类 buff 与仓库难度倍率并折进怪物属性（dev.待定）

- 启封去掉「天启注视」（`base_damage 0.5→1.0`、`enemy_hp_pct 40→80`）并清理状态页／伤害明细／烙印页对应文案；清零未生效的 `agi_rate` 并删向导对应句。
- 新增 `XTianqiOpeningFold` 与折算表 `opening_fold_table.json`（410 条，豁免 `270` 秃头男与 `826` 木桩），启封拆除 `8111/1460`（E1）、非守层者漏网领域（A5）、`3812/3813/3814`（A3）、深渊魔气 `186`（A4）、破阵正常模式 `1053`（E2）、破阵空壳 `1047/1048`（E3）与引路人 `1115`（E4）并折进怪物血攻防敏。
- 启封拆掉 `DCultyL3` 仓库难度倍率 ×2（E5）：怪双承伤 `2→1`、受疗与正再生回到 1 倍（17F 妖精公主治愈之歌 14%→96% 降为 14%→55%）、最大生命同步 ÷2、六围 ×2 直接写入最终值，绝对值扣血／回血／反弹／吸取同步折齐。西游档 175 角色逐字节零差异。
- 玩家可见：启封状态页与伤害明细不再显示「天启注视」，烙印页改为直写「伤害 +N%」；向导删去「战斗中敏捷能力倍率×0.8」；进入战斗不再挂「轮回困难v1」、深渊压制、非守层者漏网领域与空壳破阵免疫图标；17 层妖精公主等回血怪不再被隐藏受疗倍率翻倍放大。

## 交接板

- 下一步：cc Opus 核查本单；合批时按本单「与 T993/T992 对齐说明」核对 `enemy.gd:305`、`tianqi_enemy_line.gd:2351`、`enemy_line.json` `1460` 段与 `base_line_mode.gd` 注释。
- 用户试玩说明：启封不再挂天启注视与开场压制类纯数值 buff，怪的属性和回血更透明直观；西游档完全不变。
- 需要用户决定：无。

## 进度账

- 不动。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XEnemy._warehouse_rate` | 3 处（`git grep -nE '[^[:alnum:]_]_warehouse_rate[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方 3 处均在 `enemy.gd`（`warehouse_rate`、`_sparam_scaled` 及定义）；启封返回 1.0，西游档原样 |
| `XEnemy.param` | 105 处（`git grep -nE '[^[:alnum:]_]param[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方 105 处（含别类同名 `param`）；仅启封有 `opening_fold` 且无统一线标记的 `XEnemy` 乘折算表，西游档恒 1.0 |
| `XTianqiCombat.enemy_rates` | 2 处（`git grep -nE '[^[:alnum:]_]enemy_rates[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方 2 处（`enemy.gd:141` 及定义）；启封六围+MP 乘 `folded_warehouse_rate`，生命不乘，西游档原样 |
| `XTianqiCombat.damage_mult` | 5 处（`git grep -nE '[^[:alnum:]_]damage_mult[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方 5 处（含 `damage.gd`、`zhenqi.gd` 同名）；误伤我方显式传目标 `b`，仅打队友折回 K，打敌不受影响 |
| `XTianqiBase.gaze_row` | 4 处（`git grep -nE '[^[:alnum:]_]gaze_row[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方 4 处（`status_page.gd`、`damage.gd`、`zhenqi.gd` 及定义）；`K==1.0` 返回空数组，三处均安全跳过不留空行 |
| `XTianqiNoX6.enemy_unit` | 9 处（`git grep -nE '[^[:alnum:]_]enemy_unit[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方 9 处（`tianqi_no_x6.gd` 内部与 `tianqi_gear_card.gd:702-703`）；统一乘 `warehouse_hp_mult`，全链路同步对齐 |
| `XTianqiNoX6.heal_scale` | 15 处（`git grep -nE '[^[:alnum:]_]heal_scale[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方 15 处（`battle_logic.gd`、`damage.gd`、`tianqi_horsemen.gd`、`tianqi_no_x6.gd`）；补 `hp_dr_mult` 与骑士支 `warehouse_hp_mult`，西游档恒 1.0 |
| `XTianqiNoX6.scale_direct` | 10 处（`git grep -nE '[^[:alnum:]_]scale_direct[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方 10 处（`state_effects.gd`、`tianqi_qiling.gd`、`tianqi_qiyin_effects.gd`、`tianqi_skills.gd`）；按 `gaze` 与阵营分别对齐 `warehouse_hp_mult`，西游档原样 |
| `XGuardianRework.setup` / `xinmo_setup` | 1 处 / 2 处（`git grep -nE '(XGuardianRework\.setup|xinmo_setup)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 仅 `battle_logic.gd` 调用；守层者/鸿钧与心魔按 `mhp_raw()` 锚定时乘 `warehouse_hp_mult`，不约掉 ÷2 |
| `XTianqiHorsemen.stats` / `_knight_rec` / `_add_rec` / `_minion_rec` / `_survival_add_rec` | 仅 `tianqi_horsemen.gd` 内部调用 | 合成记录六围+MP 乘 `folded_warehouse_rate`，血量不乘，圣水加血同步乘 `warehouse_hp_mult` |
| `XTianqiGojoTrial.setup` / `XTianqiQiyinDragonRun.setup` | 各 1 处（`battle_logic.gd`） | 影子六围乘 `folded_warehouse_rate`、血量 ÷2；七首之龙目标血量乘 `warehouse_hp_mult` |
| `XBattleEventRunner._execute` / `_domain_off` | 8 处 / 5 处（`git grep -nE '(_execute|_domain_off)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 均在事件解释器内；接入 `XTianqiOpeningFold.a5_domain_off` 与 `intercept`，西游档与豁免敌群返回 `null` 原样 |
| `XBattleLogic._lotus_strike` / `XDamage._calculate` / `XZhenqi._brand_page` | 3 处 / 2 处 / 2 处 | 仅启封路径生效，西游档逐字节不变 |
| 新开关：`XTianqiNoX6.GAZE_FOLD_EQUIV`、`XTianqiOpeningFold.E1_1460_OFF` / `A5_DOMAIN_OFF` / `A3_REVELATION_OFF` / `A4_MIASMA_OFF` / `E2_POZHEN_NORMAL_OFF` / `E3_POZHEN_SHELL_OFF` / `E4_ETERNAL_OFF` / `E5_NO_WAREHOUSE` | 全部默认 `true`，各自独立可回退 | 均在 `tests/xiyou_t996_opening_fold.gd` 中覆盖 `false` 回退断言 |

## 本分支提交

- `0b56ae5d4` T996 第一段：去掉天启注视压制并等价折进敌人生命与回复
- `a9b643269` T996 第二段（A2）：清零未生效的 combat_rules.agi_rate 并清理向导文案
- `6ae6c8425` T996 第三段（E1）：拆除启封轮回困难 8111/1460 并折进敌人生命与攻击
- `3e719bc31` T996 第四段（A5）：全关启封漏网领域并将怪侧减伤与全属性+1折进属性
- `a84694bac` T996 第五段（A3/A4/E2/E3/E4）：拆除深渊与破阵开场压制并折进怪物属性
- `9621a3e34` T996 第六段（E5）：拆掉启封仓库难度倍率 DCultyL3 ×2 并同步折血与六围
- `ef0ec9486` T996 终验：同步更新受 E1/A5/E5 与 enemy_hp_pct 影响的 3 个回归测试断言
- 本提交：交付单与 6 张实机截图
