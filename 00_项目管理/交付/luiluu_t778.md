# 交付：luiluu/t778

- 车道／工作者：天启篇养成线二期 2D／小A（Gemini 4 Neon＋high，P8）
- 状态：可合并

## 变更记录草稿

### 2026-12-14 【小A·T778·未经审查】天启篇 2D 十二套招牌套正式玩法（D340）实装、详情文案、单测与 D271 消融（dev.待定）

- 依据：D340（Kyo 12-09 定稿）；候选稿 `00_项目管理/交付截图/luiluu_t671/T671_2D十二套招牌套候选.md`；协调者前置口径确认（`msg_4528d1f6b7bc`：12 套招牌套按 D340 定稿全整数固定值生效、不做四阶下推；本单不跑云端，本机前台跑全专项与回归）。
- 实装 12 套（13 个 ID）正式招牌玩法并替换 T671 `signature_interim` 过渡接管：
  - 将原 8 套 9 个 ID（`#187 不死蚩尤`、`#164 奥数璀璨`、`#201 红魔套装`、`#196 冰冷套装`、`#210 云压套装`、`#220 龙人传说`、`#6 秘术绸缎`、`#12/#217 幸运女神赐福`）以及自 2C 模板表迁出的 4 套（`#200 蓝染套装`、`#181 九天玄女`、`#182 古代遗迹`、`#160 剑来`）全部迁入 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/suit_template.json` 正式段 `signatures`（`suits` 同步由 101 套减为 97 套，零重叠）。
  - 全部招牌套配置与战斗逻辑收拢在 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_suits.gd`，总开关升级为 `XTianqiSuits.SIGNATURES`（保留 `SIGNATURE_INTERIM` 双向兼容别名），与 `ENABLED`、`TEMPLATE`、`ATTACK_STANDALONE`、`PER_TIER` 独立解耦，关闭即可无损回退原版多件档；3B 金骨件数 +1 不作用于招牌套；严格守住两套上限（含七印竞争）、攻类独立乘区同区相加、守套单套 ≤-15%／两套 ≤-19%、回复套 ≤5%、掉率 ≤10% 且去双计。
  - 公共口仅做薄调用（`damage.gd`、`tianqi_affix_battle.gd`、`battler.gd`、`actor.gd`、`battle_logic.gd`、`help_card.gd`、`gear_info.gd`），均受 `XTianqi.active` 与 `XTianqiSuits.SIGNATURES` 守卫，西游档零改动。
  - 玩家可见详情入口 `XHelpCard.detail_rows`（`signature_note_view`）与 `XGearInfo.details`（`signature_gear_lines`）已替换全部 13 个 ID 成员旧版夸张备注为简练游戏文案，探针 13/13 核对零残留。
  - 同步升级 `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 与 `03_再刷重制_Godot/03_转换工具/测试天启篇数据校验.py` 对 `signatures` 13 ID 全整数与红线校验。
- 玩家可见：天启篇（启封）12 套招牌套装（不死蚩尤、奥数璀璨、红魔套装、冰冷套装、云压套装、龙人传说、秘术绸缎、幸运女神赐福、蓝染套装、九天玄女、古代遗迹、剑来）正式启用全新专属套装机制与界面说明文字，不再残留旧版夸张描述。

## 交接板

- 下一步：
  - 请派小o（gpt-6.2-sol high）对 R4 返修复核 `luiluu/t778`（核对 P1-2 蚩尤反伤实际净 HP 损失口径与 P1-5 四骑士反伤击倒立刻停手）；复核通过后由总装合批统一跑全量云端选测。
  - T687 复量标定时专项核对下文「预算线对照与 T687 观察项」：奥数专精队收益、云压纯暗队团队升幅、龙人满层同招伤害对照、九天玄女在五阶鹰眼满暴环境下的暴击溢出、剑来双剑替代成本、蓝染高蓝长线代伤量、4 套无级别 `req_level=1` 配方套低层穿戴手感。
- 用户试玩说明：启封档下穿戴 12 套招牌套即可在说明卡／装备详情看到新版简练套装说明并在战斗中触发对应专属机制；不死蚩尤反伤、蓝染魔法代伤、红魔高伤高易伤、冰冷冰刺必中与击杀叠伤、云压暗易伤、龙人主动技叠双攻、秘术省蓝回魔、奥数波动回蓝与余波、幸运女神暴击/闪避回能、九天玄女免诅咒与治疗驱散神赐、古代遗迹战后留能与开战补能、干将莫邪合璧习得「剑来」全部实装。
- 需要用户决定：无（D340 已定稿；低阶不下推口径与不跑云端已由协调者 `msg_4528d1f6b7bc` 确认）。

## 进度账

- 养成线二期 2D（十二套招牌套正式玩法）：过渡止血（T671） → 100% 实装完成（12 套 13 ID 正式表＋战斗结算＋详情文案＋逐套单测＋D271 五档 60 场消融报数）。

## 优化登记草稿

| 编号 | 模块／位置 | 改动说明 | 回退方式 | 状态 |
| --- | --- | --- | --- | --- |
| O-716 | `modes/xiyou/core/tianqi_suits.gd` | 将 T671 `SIGNATURE_INTERIM` 9 ID 过渡接管升级为正式总开关 `XTianqiSuits.SIGNATURES`（保留 `SIGNATURE_INTERIM` 双向兼容别名），承载 D340 全部 12 套（13 ID）正式招牌套机制与说明卡视图 | `XTianqiSuits.SIGNATURES = false` 无损回退原版多件档、全部招牌机制与文案视图短路 | 保留 |

## 可优化（流程／工具／效率）

- 已做：保留 `XTianqiSuits.SIGNATURE_INTERIM` 双向 property 别名同步 `SIGNATURES`（回退方式：删除该 property 别名即可），避免并行未合并分支旧引用编译报错；新增 `XTianqiSuits.last_sig_stats` 战后只读内存快照便于消融脚本零侵入采集 12 套实测触发数据（回退方式：删该静态字段即可）。

## 低阶下推口径与 12 套成员 `req_level` 现状说明（协调者 `msg_4528d1f6b7bc` 定案）

本单按协调者确认的选项 A 执行：**12 套招牌套一律直接按 D340 定稿全整数固定值生效，不做模板套四阶下推**。原因见下表（数据库 `Weapons.json`／`Armors.json` 真实 `req_level` 现状）：

| 套装编号 | 套名 | 真实成员 `req_level` | 若按模板四阶下推的问题 | 留 T687 复量关注 |
| --- | --- | --- | --- | --- |
| #201 / #196 / #210 / #200 | 红魔／冰冷／云压／蓝染 | 全部 `req_level=1`（原版无级别配方套） | 会被永久锁死在 1 阶，偏离 D340 定稿数值 | 低层获取节点与手感 |
| #6 | 秘术绸缎 | 23～25 级 | 缩至 1～2 阶，偏离 5%/10% | 23～25 级阶段蓝耗与回魔手感 |
| #12 / #217 | 幸运女神赐福（普通／至臻） | 28～30 级 / 33 级 | 同落 2 阶无法拉开 +5%/+8% | 掉率与 TP 节奏 |
| #220 / #164 | 龙人传说 / 奥数璀璨 | 50 级 / 55 级 | 落 3 阶偏离定稿值 | 50～55 级过渡强度 |
| #160 / #187 / #181 / #182 | 剑来 / 不死蚩尤 / 九天玄女 / 古代遗迹 | 65 级 / 70 级 | 本身已满 4 阶 | 高层成套节奏 |

## 玩家实际详情入口（`XHelpCard.detail_rows`）12 套（13 ID）实测探针输出

由 `tests/xiyou_tianqi_t778_suit_signatures.tscn` 实机调 `XHelpCard.detail_rows(rec, 300.0)` 逐套采集（全部 13 个 ID 零残留旧版夸张描述）：

- `#187` 不死蚩尤头盔：`\c[3]\lock[1]套装：不死蚩尤（6件）受到敌人直接攻击时，反弹30%伤害（无视防御、不暴击，每回合最多3次，单次不超过自身最大生命15%） | 套装：不死蚩尤（4件）最大生命+10%，受到伤害-10% | 套装：不死蚩尤（2件）每回合回复5%最大生命`
- `#164` 奥术璀璨外套：`\c[3]\lock[1]套装：奥数璀璨（6件）奥术波动类招式命中后，追加一段20%伤害的奥术余波 | 套装：奥数璀璨（4件）奥术伤害+12%，施放奥术波动类招式时回复5%最大魔法 | 套装：奥数璀璨（2件）奥术伤害+6%`
- `#201` 红魔重盔：`\c[3]\lock[1]套装：红魔套装（3件）造成伤害+15%，受到伤害+15%`
- `#196` 冰冷铜盔：`\c[3]\lock[1]套装：冰冷套装（3件）寒冰伤害+10%，冰刺术必中；寒冰伤害20%概率使目标敏捷-15%（2回合，首领减半）；本场每击倒1名敌人寒冰伤害+3%，最多3层`
- `#210` 云压项链：`\c[3]\lock[1]套装：云压套装（2件）黑暗伤害+6%；造成伤害时30%概率附加「云压」，使目标受黑暗伤害+10%（2回合，首领减半）`
- `#220` “至臻”龙人士兵头盔：`\c[3]\lock[1]套装：龙人传说（3件）造成伤害+10%；每次施放主动伤害技能后，物攻与魔攻+3%（2回合，最多3层）`
- `#6` 秘术绸缎高冠：`\c[3]\lock[1]套装：秘术绸缎（4件）全元素伤害+10%；耗蓝元素法术蓝耗-15%，每次施放回复3%最大魔法 | 套装：秘术绸缎（2件）全元素伤害+5%`
- `#12` 幸运女神的眷顾：`\c[3]\lock[1]套装：幸运女神赐福（2件）物品掉落率+5%；暴击或闪避时回复10点能量（每回合最多1次）`
- `#217` “至臻”幸运女神的眷顾：`\c[3]\lock[1]套装：幸运女神赐福·至臻（2件）物品掉落率+8%；暴击或闪避时回复10点能量（每回合最多1次）`
- `#200` 蓝钴重盔：`\c[3]\lock[1]套装：蓝染套装（3件）受到伤害-10%；受到直接伤害时，25%伤害改由魔法值承担`
- `#181` 九天玄女簪：`\c[3]\lock[1]套装：九天玄女（5件）治疗技能额外驱散目标1个可清除减益，并赋予2回合「神赐」（暴击率+8%） | 套装：九天玄女（3件）治疗量+10%，免疫诅咒类异常`
- `#182` 古代遗迹护手：`\c[3]\lock[1]套装：古代遗迹（2件）战后保留50%当前能量（上限50）；开战能量不足30时补至30`
- `#160` 干将：`\c[3]\lock[1]套装：剑来（2件）习得战技「剑来」，剑类物理技能伤害+6%`

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiSuits.attack_mult` | 81 处（`git grep -nE '[^[:alnum:]_]attack_mult[[:space:]]*\(' -- '*.gd'`） | 调用方 81 处逐处结论：尾部带默认值的可选参数 `item: Dictionary = {}, options: Dictionary = {}, dmg_mode: String = ""`，既有 3 参／5 参调用全部向后兼容；生产入口 `modes/xiyou/core/damage.gd:570` 传入 `item, options, mode` 支持 #160 剑类物理模式校验（R1 P2-3）与 #196 冰冷击杀叠层；西游档与开关关恒返回 `1.0`。 |
| `XTianqiSuits.bonuses_of` | 8 处（`git grep -nE '[^[:alnum:]_]bonuses_of[[:space:]]*\(' -- '*.gd'`） | 调用方 8 处逐处结论：签名不变；新增首句西游／关开关短路并按 `template_of` → `signature_of` 顺序解析（`suits` 与 `signatures` 零重叠，兼顾历史测试覆写 `suits` 夹具）；西游档与关开关原样返回 `bonuses`。 |
| `XTianqiSuits.affix_entries` | 2 处（`git grep -nE '[^[:alnum:]_]affix_entries[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：生产入口 `modes/xiyou/core/tianqi_affix_battle.gd:141` 照旧接收词条数组，新增兼容 `b.tqAffixes` 数组以支持单档多词条招牌（#187 4 件同给 `mhp` 与 `damage_reduction`）；西游档恒返回 `[]`。 |
| `XTianqiSuits.SIGNATURES` / `SIGNATURE_INTERIM` | 17 处（`git grep -nE 'XTianqiSuits\.(SIGNATURES|SIGNATURE_INTERIM)' -- '*.gd'`） | 调用方 17 处逐处结论：正式总开关升格为 `SIGNATURES` 并保留 `SIGNATURE_INTERIM` 双向兼容别名；`xiyou_tianqi_ledger.gd`／`xiyou_tianqi_ledger_p3.gd`／`xiyou_tianqi_phase4_modules.gd`／`xiyou_tianqi_t671_suit_signatures.gd`／`t671_suit_signatures_ablation.gd` 已同步更新并通过实测。 |
| `XTianqiAffixBattle._cost` | 24 处（`git grep -nE '[^[:alnum:]_]_cost[[:space:]]*\(' -- '*.gd'`） | 调用方 24 处逐处结论：实际仅 `XTianqiAffixBattle.cost` 与单测调本函数；仅对穿 #6 秘术绸缎 4 件且施放耗蓝元素法术时的 `mp` 减耗并入原有 `skill_cost` `cap_total=50%` 封顶池，不改 TP 消耗、不超封顶、西游档与关开关零变化。 |
| `XDamage._calculate` / `XBattleLogic` / `XBattler` / `XActor` / `XHelpCard` / `XGearInfo` / `XTianqiHorsemen` | 均为薄调用或停手守卫（见 `git diff`） | 所有薄调用均调用 `XTianqiSuits.*`，首句均带 `XTianqi.active` 与 `SIGNATURES` 短路；R1 同步补齐 `act`／`_forced_run_body`／`execute` 成对帧守卫与 `note_cast` 实付 MP 记录，并将 `aizen_mp_absorb` 移至 `_execute_hp_damage` 护盾吸收之后、真正扣 HP 之前；R2 在 `battle_logic.gd` 的 `act` 与 `horseman_strike` 增加 `_horseman_root_kind` 与 `_is_horseman_direct` 明确区分四骑士主技能直伤与机制追加段（`follow` 等）；R3 在 `horseman_strike` 补齐薄调用 `XTianqiSuits.after_horseman_strike` 复接不死蚩尤 6 件反伤挂点；R4 在 `horseman_strike` 补写 `r.hp_loss`（保留展示伤 `r.hp`/`shown` 口径不变）、`tianqi_suits.gd` 双入口统一按 `r.hp_loss` 结算蚩尤反伤，并在 `tianqi_horsemen.gd` 全部多段/多目标循环及 `_follow_up` 补齐 `u.is_alive()` 停手守卫；已通过 `发行空壳.py check`（116 脚本 1265 函数全过）、`xiyou_determinism`（372/372）与 `xiyou_tianqi_horsemen_battle`（154/154）。 |

## 数值报告：D271 五档三种子消融逐种子分布（60 场，全部计入、0 中止）

- 脚本：`03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t778_suit_signatures_ablation.tscn`（严格前台单进程跑完，带 `--audio-driver Dummy`）。
- 口径：D271 五档基准队（X 寻常／A 艰险／B 九死／C 炼狱／D 证道）× 33 层 × 1 队 × 3 种子（`1=war, 2=famine, 3=death`），`max_turns=25`，`artifact=none`，`CAP_NINE=false, SPLIT_CAPS=true, POOL_SUIT=true, SIGNATURES=true`。
- 四组模式：
  - `base_uncap`：无套装基线（剥去原版与七印套装，留词条与白板）
  - `sig_pack_a`：输出1 `#201 红魔(3)+#210 云压(2)`、输出2 `#220 龙人(3)+#182 古代遗迹(2)`、坦辅 `#187 不死蚩尤(6)+#217 至臻幸运女神(2)`
  - `sig_pack_b`：输出1 `#164 奥数璀璨(6)+#12 幸运女神(2)`、输出2 `#196 冰冷(3)+#160 剑来(2)`、坦 `#200 蓝染(3)+#182 古代遗迹(2)`、辅 `#181 九天玄女(5)+#12 幸运女神(2)`
  - `sig_mishu`：输出 `#6 秘术绸缎(4)+#210 云压(2)`、坦辅 `#200 蓝染(3)+#217 至臻幸运女神(2)`

### 汇总对照表（五档 × 四模式，全部计入、0 剔除）

| 档位（难度） | `base_uncap` 胜率／中位回合（胜中位） | `sig_pack_a` 胜率／中位回合（胜中位） | `sig_pack_b` 胜率／中位回合（胜中位） | `sig_mishu` 胜率／中位回合（胜中位） |
| --- | --- | --- | --- | --- |
| X（寻常） | 2/3 (66.7%) ／ 16 (12) | 3/3 (100.0%) ／ 11 (11) | 3/3 (100.0%) ／ 14 (14) | 3/3 (100.0%) ／ 14 (14) |
| A（艰险） | 1/3 (33.3%) ／ 18 (18) | 2/3 (66.7%) ／ 18 (15) | 2/3 (66.7%) ／ 16 (17) | 1/3 (33.3%) ／ 20 (20) |
| B（九死） | 2/3 (66.7%) ／ 13 (14) | 2/3 (66.7%) ／ 6 (11.5) | 2/3 (66.7%) ／ 8 (9.5) | 2/3 (66.7%) ／ 15 (15.5) |
| C（炼狱） | 3/3 (100.0%) ／ 5 (5) | 3/3 (100.0%) ／ 5 (5) | 3/3 (100.0%) ／ 6 (6) | 3/3 (100.0%) ／ 5 (5) |
| D（证道） | 3/3 (100.0%) ／ 1 (1) | 3/3 (100.0%) ／ 1 (1) | 3/3 (100.0%) ／ 1 (1) | 3/3 (100.0%) ／ 1 (1) |

### 逐种子明细表（全部 60 场，均未剔除）

| 档位 | 种子（线） | `base_uncap` | `sig_pack_a`（含关键触发数） | `sig_pack_b`（含关键触发数） | `sig_mishu`（含关键触发数） | 剔除情况 |
| --- | --- | --- | --- | --- | --- | --- |
| X | s1 (war) | won 8t | won 11t（蚩尤反伤 11,263/63次、云压 12、龙人 6、古代 +17TP、幸运 +110TP） | won 8t（蓝染代伤 6,586/54次、玄女驱散 12/神赐 16、幸运 +110TP） | won 14t（蓝染 56,739/290次、云压 25、幸运 +120TP） | 没剔除 |
| X | s2 (famine) | won 16t | won 11t（蚩尤 9,479/47次、云压 19、龙人 11、古代 +17TP、幸运 +120TP） | won 14t（蓝染 24,969/94次、玄女驱散 10/神赐 28、古代 +19TP、幸运 +150TP） | won 14t（蓝染 25,827/128次、云压 28、幸运 +140TP） | 没剔除 |
| X | s3 (death) | timeout 25t | won 8t（蚩尤 3,251/32次、云压 11、龙人 2、古代 +15TP、幸运 +80TP） | won 20t（蓝染 23,061/111次、玄女驱散 13/神赐 42、冰冷击杀 1、幸运 +245TP） | won 25t（蓝染 27,683/139次、云压 48、幸运 +230TP） | 没剔除 |
| A | s1 (war) | lost 16t | won 10t（蚩尤 10,025/58次、云压 1、龙人 6、古代 +26TP、幸运 +90TP） | won 14t（蓝染 40,622/149次、玄女驱散 14/神赐 29、冰冷击杀 1、幸运 +80TP） | lost 15t（蓝染 57,842/273次、云压 16、幸运 +130TP） | 没剔除 |
| A | s2 (famine) | won 18t | won 20t（蚩尤 8,533/70次、云压 5、龙人 13、古代 +22TP、幸运 +181TP） | won 20t（蓝染 12,102/57次、玄女驱散 7/神赐 34、冰冷击杀 1、幸运 +81TP） | won 20t（蓝染 26,528/136次、云压 32、幸运 +190TP） | 没剔除 |
| A | s3 (death) | lost 18t | lost 18t（蚩尤 18,220/67次、云压 5、龙人 11、古代 +18TP、幸运 +140TP） | lost 16t（蓝染 14,109/42次、玄女驱散 10/神赐 30、古代 +8TP、幸运 +100TP） | lost 22t（蓝染 38,085/170次、云压 26、幸运 +130TP） | 没剔除 |
| B | s1 (war) | won 13t | won 17t（蚩尤 28,089/59次、云压 3、古代 +17TP、幸运 +149TP） | won 8t（蓝染 8,414/50次、玄女驱散 5/神赐 20、幸运 +130TP） | won 15t（蓝染 46,234/131次、秘术回蓝 27,624/12次、云压 12） | 没剔除 |
| B | s2 (famine) | won 15t | won 6t（蚩尤 628/9次、云压 1、古代 +19TP、幸运 +90TP） | won 11t（蓝染 12,858/41次、玄女驱散 3/神赐 24、古代 +24TP、幸运 +139TP） | won 16t（蓝染 35,645/96次、秘术回蓝 34,296/12次、云压 11） | 没剔除 |
| B | s3 (death) | lost 7t | lost 5t（蚩尤 2,810/11次、云压 2、古代 +2TP、幸运 +10TP） | lost 5t（蓝染 996/13次、玄女驱散 5/神赐 12、古代 +10TP、幸运 +40TP） | lost 7t（蓝染 16,513/48次、秘术回蓝 10,796/4次、云压 4） | 没剔除 |
| C | s1 (war) | won 5t | won 5t（蚩尤 20,276/3次、云压 4、龙人 5、幸运 +50TP） | won 7t（蓝染 7,678/22次、玄女驱散 4/神赐 14、冰冷击杀 1、幸运 +90TP） | won 5t（蓝染 8,652/16次、秘术回蓝 4,678/2次、云压 7） | 没剔除 |
| C | s2 (famine) | won 5t | won 3t（蚩尤 414/3次、龙人 4、古代 +10TP、幸运 +30TP） | won 5t（蓝染 14,068/53次、玄女驱散 2/神赐 8、古代 +16TP、幸运 +80TP） | won 3t（蓝染 1,377/14次、秘术回蓝 5,221/2次、云压 4） | 没剔除 |
| C | s3 (death) | won 8t | won 6t（云压 2、龙人 3、古代 +8TP、幸运 +69TP） | won 6t（蓝染 17,503/56次、玄女驱散 1/神赐 7、冰冷击杀 1、古代 +18TP） | won 8t（蓝染 12,630/47次、秘术回蓝 10,415/4次、云压 4） | 没剔除 |
| D | s1 (war) | won 1t | won 1t（蚩尤 772/6次、云压 1、龙人 1、古代 +18TP、幸运 +10TP） | won 1t（蓝染 114/2次、冰冷击杀 1、古代 +29TP、幸运 +20TP） | won 1t（蓝染 476/6次、云压 4、幸运 +10TP） | 没剔除 |
| D | s2 (famine) | won 2t | won 2t（蚩尤 965/8次、云压 2、龙人 1、古代 +25TP、幸运 +20TP） | won 2t（蓝染 4,414/11次、古代 +22TP、幸运 +40TP） | won 2t（蓝染 4,466/15次、云压 2、幸运 +20TP） | 没剔除 |
| D | s3 (death) | won 1t | won 1t（蚩尤 565/5次、云压 1、龙人 1、古代 +15TP、幸运 +10TP） | won 1t（蓝染 536/13次、冰冷击杀 1、古代 +18TP、幸运 +20TP） | won 1t（蓝染 717/15次、云压 1、幸运 +10TP） | 没剔除 |

统计量说明（按上表 60 场逐种子明细重算，每模式 n=15，0 剔除，超时照计，标准差为总体标准差；R1 按 P2-1 校正，未重跑 60 场长消融）：
- `base_uncap`：总胜率 11/15 (73.3%)，回合范围 1～25，全场中位 8，胜场中位 8，均值 10.53，总体标准差 7.06（样本标准差 7.31）；
- `sig_pack_a`：总胜率 13/15 (86.7%)，回合范围 1～20，全场中位 6，胜场中位 6，均值 8.27，总体标准差 5.95（样本标准差 6.16）；
- `sig_pack_b`：总胜率 13/15 (86.7%)，回合范围 1～20，全场中位 8，胜场中位 8，均值 9.20，总体标准差 6.16（样本标准差 6.37）；
- `sig_mishu`：总胜率 12/15 (80.0%)，回合范围 1～25，全场中位 14，胜场中位 11，均值 11.20，总体标准差 7.65（样本标准差 7.92）。

> 口径说明（R1 P2-1）：本表为整包贴套标横比，用于观察 60 场实测胜率、回合与触发频次；单套开关对照及各预算线同口径专项对照（奥数专精、云压纯暗队、龙人满层同招、玄女满暴溢出、剑来双剑替代成本）统一留 T687 复量专项核对。

### 候选稿第五节预算线逐套实测报数（区分已发生实测／夹具验证／留 T687 专项，未改动 D340 定稿数）

1. **#187 不死蚩尤**：【夹具验证】2 件回血 5%、4 件生命 +10% 与承伤 -10% 均入池管控，6 件仅敌人直接攻击反弹 30%（每回合 ≤3 次、单次 ≤15% MHP 封顶，R1 已封堵派生／反击／DOT）。【已发生实测】60 场整包 `sig_pack_a` 正触发行全队合计反伤（扣盾前）414～28,089（3～70 次）。【留 T687 专项】反伤实际扣血占比分母对照。
2. **#164 奥数璀璨**：【夹具验证】2/4 件 +6%/+12% 不累加、主动直接施放奥术波动回 5% MP 且多段仅 1 次、6 件余波精确 +20%（R1 已封堵派生／七印派生／再释放／反射二次余波与回蓝）。【已发生实测】D271 随机抽队未配奥术波动，33 层 0 触发。【留 T687 专项】奥术专精队专项复量（核对 ×1.12 与 +20% 余波合计收益口径）。
3. **#201 红魔套装**：【夹具验证】独立乘区 +15% 与承伤侧独立 ×1.15 对冲正确。【已发生实测】整包 `sig_pack_a` 在 X/A/B 档胜场缩短（如 B 胜中位 14→11.5），A s3 仍 18t 落败、B s3 5t 落败。【留 T687 专项】单套开关对照以剥离整包混穿影响。
4. **#196 冰冷套装**：【夹具验证】冰刺必中、寒冰伤 20% 挂敏捷 -15%（首领减半）、击倒 3 层满层 ×1.19（≤本系 ×1.20 预算线）与延迟击倒收尾；P2-4 口径明确击倒叠层仅认常规直接结算 `apply`、不含 DOT 跳伤。【已发生实测】D271 随机队中观察到单场 1 层击杀叠层（X s3、A s1/s2、C s1/s3、D s1/s3）。
5. **#210 云压套装**：【夹具验证】暗伤 +6%、直接伤害 30% 挂云压（目标受黑暗伤 +10%、首领减半 5%、不穿免疫）；P2-4 口径明确挂点仅认常规直接结算 `apply`、不含 DOT 跳伤。【已发生实测】单场正触发 1～48 次（`sig_pack_a` 1～19 次、`sig_mishu` 1～48 次）。【留 T687 专项】纯暗队单套与 5+2 混穿的团队暗伤升幅对照。
6. **#220 龙人传说**：【夹具验证】常驻 +10%、主动伤害技能后双攻 +3%/层（最高 3 层 +9%，R1 已排除伤害道具与修复强制行动帧残留）。【已发生实测】`sig_pack_a` 正触发 1～13 次。【留 T687 专项】叠满 3 层后同招对照，核验与模板 5 件档 ×1.15 的精确差幅。
7. **#6 秘术绸缎**：【夹具验证】2/4 件全元素 +5%/+10% 不累加，蓝耗 -15% 并入 `skill_cost` 50% 封顶池，4 件 3% 回魔按本次实付 MP > 0 触发（R1 已堵住 0 MP 百分比法术与减耗归零误回魔、及强制行动帧残留）。【已发生实测】`sig_mishu` 在 B/C 档正触发样本 2～12 次、回复 MP 4,678～34,296。
8. **#12/#217 幸运女神赐福**：【夹具验证】掉率普通 +5%／至臻 +8% 去双计严守 ≤10% 红线，暴击／闪避每回合最多 1 次回 10 TP。【已发生实测】单场全队净回能量 +10～+245 TP（明细为全队净 TP 统计）。【留 T687 专项】单人单场实际触发次数统计。
9. **#200 蓝染套装（重点报数留 T687）**：【夹具验证】3 件承伤 -10%，仅对敌人直接伤害生效并在护盾／阻伤之后、真正扣 HP 前结算 25% MP 代伤（R1 已封堵派生／器灵／机制直扣／反击／DOT 并后移至护盾后）；与灰印 5 件联动不构成无限免死（次击残血高蓝照常阵亡）。【已发生实测】单人穿戴（`sig_pack_b`）单场代伤 MP 114～40,622（2～149 次）；双坦辅同穿（`sig_mishu`）最高代伤 MP 为 **A s1 57,842 MP（273 次）**，最高触发次数为 **X s1 290 次（56,739 MP）**（R1 P2-1 校正两处对应关系）。【留 T687 专项】高蓝极限配装与高护盾顺序长线对照。
10. **#181 九天玄女（重点报数留 T687）**：【夹具验证】3 件治疗 +10% 与免诅咒；5 件仅响应治疗技能驱散 1 个可清除减益并赋予 2 回合神赐 +8% 暴击（R1 已排除治疗道具威德舍利）。【已发生实测】正触发单场驱散 1～14 次、神赐刷新 7～42 次。【留 T687 专项】对照 D334 五阶鹰眼满暴环境核算暴击率溢出比例与净收益。
11. **#182 古代遗迹**：【夹具验证】战后保留 50% 当前能量（上限 50）、开战不足 30 补至 30；P2-2 口径明确跨场留能为**同局内存跨场生效，读档重开不改存档结构**。【已发生实测】单场独立开战净补 +0～+29 TP（60 场脚本每场重开状态，不含跨战留能实测）。
12. **#160 剑来**：【夹具验证】真实干将（W1560）+莫邪（A3702）习得天启重标 3574「剑来」（TP 35、CD 3）且剑类物理技能伤 +6%（R1 P2-3 已校验伤害模式为 `physical`，排除 `magical` 剑招与道具），脱下或被 2 套上限挤掉立刻收回。【留 T687 专项】60 场脚本为贴套标模式，真实双剑占主副手位的替代成本留 T687 实测。

## R1 返修（针对小o 换家核查 4 项 P1 与 4 项 P2）

### 4 项战斗机制 P1 改法与回归断言
1. **P1-1 强制行动未收招牌帧**：
   - **改法**：将 `XTianqiSuits.begin_action`／`end_action` 改为在 `modes/xiyou/battle/battle_logic.gd` 的 `act`（1672／1794 行）、`_forced_run_body`（2448／2483 行）与 `execute`（2878／2886 行）三处**严格成对配对**（含外部直调 `logic.execute` 如芙空／咩咩子退出也必归 0），移除 `_execute_body` 原孤立 `begin_action` 并改为 `XTianqiSuits.note_cast` 记录最终招式与实扣 MP；`end_action` 同步抽离 `_confirm_ice_pending` 确保延迟击倒确认。
   - **新回归断言**：`tests/xiyou_tianqi_t778_suit_signatures.gd` 中的 `r1_p1_1_forced_run_frame_clean`（真实 `_forced_run` 放耗蓝火法后再 `act` 放同一技能，验证龙人叠层 1→2、秘术回魔 1→2、帧深度归 0；再测强制行动后 `act` 放必失误奥术波动兜底回魔 5% MMP、独立 `execute` 帧深度归 0、冰冷 `immortal` 延迟击倒确认）。
2. **P1-2 派生伤害误触发蓝染、蚩尤与奥术余波/回蓝**：
   - **改法**：在 `modes/xiyou/core/tianqi_suits.gd` 新增统一守卫 `_is_non_direct_context(logic)`，拦截 `extra_depth`、`XTianqiWeakAffix` 的 `DERIVED`/`COUNTER`/`RECAST`/`FOLLOW` 与 `in_derived`、`_reflecting`、`XTianqiSkills.counter_depth`、`XTianqiQiyinEffects.in_derived`、`XTianqiWeaponRework.deriving`、`XTianqiQiling.striking`、`XLiuying.sub`、`XTianqiMiemiezi._in_derived`、`XToji.internal`、`xaffix.depth`、`xtqs.depth`；
     - 蓝染（#200）`aizen_mp_absorb` 限定 `direct` 且 `u is XEnemy and t is XActor` 且非上述派生／非直接上下文，并将调用点从 `execute_hp_damage` 前移至 `_execute_hp_damage` 的 `t.absorb_shield(value)` 之后、真正扣 HP 之前（同步用 `_horseman_direct`/`_aizen_direct` 排除器灵与非四骑士机制直扣）；
     - 蚩尤（#187）6 件与奥数璀璨（#164）4 件回蓝／6 件余波均加 `not non_direct` 守卫（含 `reflected`/`counter` 排除）。
   - **新回归断言**：`r1_p1_2_derived_indirect_guards`（覆盖蓝染无盾直伤正例、全盾 0 耗蓝、半盾击穿净伤 25% 耗蓝、弱者派生／器灵派生／机制直扣／原生反击／兵器派生／甚尔反弹／灼烧 DOT 反例；蚩尤直伤正例与派生／反击／兵器／甚尔／DOT 反例；奥数波动主动命中正例与弱者派生／七印派生／词条再释放／原生反射反例）。
3. **P1-3 伤害／治疗道具误触发龙人与玄女**：
   - **改法**：在 `tianqi_suits.gd` 的 `_is_heal_skill`、`_is_arcane_wave`、`_is_ice_lance`、`_is_sword_phys_skill`、`_is_element_spell` 与 `end_action` 龙人分支全部显式检查 `XBattleLogic.is_item(sk)` 排除道具。
   - **新回归断言**：`r1_p1_3_items_excluded`（正式 `lg.act` 用真实伤害道具 `Items` 393「斩仙飞剑」打敌不叠龙人；正式 `lg.act` 用真实治疗道具 `Items` 392「威德舍利」治队友不驱散 83「命之诅咒」且不赋神赐）。
4. **P1-4 实际蓝耗为零的元素法术仍触发秘术回魔**：
   - **改法**：在 `battle_logic.gd` `_execute_body` 的 `pay_skill_cost` 前后计算实际扣除 MP `_sig_mp_paid = maxf(0.0, maxf(0.0, u.mp_before) - maxf(0.0, u.mp_after))` 并经 `XTianqiSuits.note_cast` 写入行动帧；`end_action` 秘术 4 件回魔严格要求本次实际扣除 MP > 0（裸调无帧路径同步校验 `skill_cost.mp > 0`）。
   - **新回归断言**：`r1_p1_4_mishu_zero_actual_mp`（0 MP 经 `lg.act` 施放 25% 当前 MP 元素法术不回魔；经 100% 减耗实付 0 MP 放耗蓝 100 元素法术不回魔；有 MP 正常实付 85 MP 放同法术正常回 3% MMP）。

### 4 项 P2 收口
- **P2-3（代码修复＋断言）**：`damage.gd:570` 向 `XTianqiSuits.attack_mult` 传入最终伤害模式 `mode`，`_is_sword_phys_skill` 严格校验伤害模式为 `"physical"`（空时回退 `XDamage.item_mode(skill, true)`）；新回归断言 `r1_p2_3_jianlai_magical_mode_excluded` 覆盖剑种＋物理元素＋`magical` 模式边界夹具与 `options.mode = "magical"` 均返回 `1.0`，真实 3574 剑来与物理剑技仍返回 `1.06`。
- **P2-1（交付单重算校正，未重跑 60 场）**：按现有 60 场逐种子明细重算并修正四模式汇总中位数／胜场中位数／均值／总体标准差；校正蓝染 `sig_mishu` 最高 MP（A s1 57,842／273 次）与最高触发次数（X s1 56,739／290 次）；逐套清晰标注已发生实测／夹具验证／留 T687 专项。
- **P2-2／P2-4（口径写入交付单与代码注释）**：古代遗迹（#182）跨场留能为同局内存跨场生效，读档重开不改存档结构；云压（#210）与冰冷（#196）击倒叠层仅认常规直接结算 `apply`，不含 DOT 跳伤。

## R2 返修（针对小o R1 复核最后 1 项 P1-2）

### P1-2 死亡骑士机制追加段与主技能区分
- **根因**：`modes/xiyou/core/tianqi_horsemen.gd:1059`（红/蓝宝石、圣水）与 `:1071`（本体战神圣剑）在主动作内调用 `_follow_up`，`:1129` 以 `"tianqi_horseman": "follow"` 合成「追加普攻」并经 `horseman_strike` 结算；R1 的 `battle_logic.gd:3057` 仅判断 `skill.has("tianqi_horseman")`，将 `follow` 追加普攻误放行为直接伤害，导致蓝染 3 件误扣 500 MP。
- **改法**：
  - 在 `modes/xiyou/battle/battle_logic.gd` 的 `act`（四骑士合成技能分支）备份并记录当前主动作根类型 `_horseman_root_kind = str(skill.get("tianqi_horseman", ""))`；
  - 在 `battle_logic.gd` 新增 `_HORSEMAN_DERIVED_KINDS := ["follow"]` 与 `_is_horseman_direct(u, skill)`，在 `horseman_strike` 中以 `_horseman_direct = _is_horseman_direct(u, skill)` 严格区分：仅当 `u is XEnemy`、技能带非空 `tianqi_horseman`、不含派生标记 `tianqi_horseman_derived`、不在 `_HORSEMAN_DERIVED_KINDS`（排除 `follow`），且处于 `act` 骑士主动作帧内时与 `_horseman_root_kind` 一致，才判为骑士主技能直伤放行蓝染；其余机制追加段与非四骑士调用均判非直伤（蓝染与蚩尤均不得触发，且 `horseman_strike` 不走 `after_apply` 亦不触发蚩尤）。
- **全库 `horseman_strike` 与四骑士 `_skill` 排查结论**（R3 同步勘误计数）：
  - 全库 `horseman_strike` 共 5 处生产调用（4 个文件）：`modes/xiyou/core/tianqi_horsemen.gd:1350`（四骑士战斗）、`modes/xiyou/core/tianqi_rewards.gd:605,616`（我方遗物追加普攻／雷火弹，无 `tianqi_horseman` 且为我方出手，不触发）、`modes/xiyou/core/tianqi_weapon_rework.gd:179`（我方紫霞溅射，无 `tianqi_horseman` 且标 `DERIVED`／`deriving`，不触发）、`modes/xiyou/core/tianqi_gojo_trial.gd:574`（伏魔御厨子回合末领域斩击，无 `tianqi_horseman`，不触发）。
  - `tianqi_horsemen.gd` 全部 24 处 `_skill(...)` 调用展开动态宝石类型后为 15 类主伤害技能（`add_attack`/`sea`/`landing`/`bankrupt`/`sword_rain`/`defy_cry`/`bash`/`minion_brick`/`minion_sneeze`/`finale`/`holy_sword`/`fireworks`/`bomb`/`wave`/`crackle`，其中 `bomb` 火/雷段经 `_with_element` 保持 `"bomb"`）、6 类无伤辅助（`red`/`blue`/`holy`/`doom_cast`/`kindle`/`minion_cheer`）与 1 类机制追加段 `_follow_up`（`"follow"`，已被黑名单与 `_horseman_root_kind` 双重隔离）。
- **新回归断言与去掉修复必红验证**：
  - 在 `tests/xiyou_tianqi_t778_suit_signatures.gd` 新增 `r2_p1_2_horseman_follow_vs_main`：① 死亡骑士·勇者本体战经正式 `act` 放红宝石触发 `follow` 追加普攻打蓝染 3 件＋蚩尤 6 件佩戴者（反例：造成 28,303 真实 HP 伤，蓝染计数 0、代扣 MP 0、全员 MP 维持 500、蚩尤反伤 0）；② 同一死亡骑士经正式 `act` 放主伤害技能「现在一切结束了」（`finale`，正例：蓝染正常代伤，全员 MP 实扣、账本 > 0）；③ 同一死亡骑士经正式 `act` 放 1 段「神圣剑」（`holy_sword` 主伤 1 段 + `follow` 追加 1 段，同动作分离：蓝染计数仅 `+1` 而非 `+2`）。
  - **去掉修复必红实测**：未合入 `battle_logic.gd` 修复前单跑该场景明确失败：`FAIL r2_p1_2_horseman_follow_vs_main [false,28303.0,false,{"aizen_mp_paid":500.0,"aizen_triggers":1},false,5,2500.0,false,2]`（`22/23`）；合入修复后复跑 `23/23` 退出码 0。

## R3 返修（针对小o R2 复核最后 1 处 P1-2 漏口）

### P1-2 四骑士主技能直伤补齐不死蚩尤 6 件反伤挂点
- **根因**：四骑士主技能直伤（`_is_horseman_direct == true`，如 `finale`、`holy_sword`）经 `modes/xiyou/battle/battle_logic.gd:3065` `horseman_strike` 结算，不经 `apply`／`XTianqiSuits.after_apply`，因此在 R2 中已触发蓝染 MP 代伤但绕过了不死蚩尤 6 件反伤挂点（实测神圣剑主伤扣 25,421 HP、应反 7,626，实测 0 次）。
- **改法**：
  - 在 `modes/xiyou/core/tianqi_suits.gd` 抽离共用函数 `_apply_chiyou_reflect`（按本次所受净伤害 30%、无视防御、不暴击、每回合最多 3 次、单次 ≤ 自身最大生命 15%、带 `extra_depth` 守卫不触发二次反伤/随击），由 `after_apply` 与新增薄入口 `XTianqiSuits.after_horseman_strike(logic, u, skill, t, r, direct)` 共用；
  - `after_horseman_strike` 返回 `void`，首句守卫 `not direct or not _sig_active(logic)`（西游档／关开关直接返回，发行空壳自动生成 `pass`），同时校验 `_is_non_direct_context(logic)`、`u is XEnemy and dt is XActor and hp_skill and hp_dealt > 0.0 and u.is_alive()`；
  - 在 `modes/xiyou/battle/battle_logic.gd` 的 `horseman_strike` 内保留 `hm_direct := _is_horseman_direct(u, skill)`，在结算 `r.hp` 与 `_die(t)` 之后、`r.views = views([t, u])` 之前调用 `XTianqiSuits.after_horseman_strike(self, u, skill, t, r, hm_direct)`；机制追加段（`follow`）及其他非四骑士调用点均因 `hm_direct == false` 保持蓝染与蚩尤 0 触发。
- **新回归断言与去掉修复必红验证**：
  - 在 `tests/xiyou_tianqi_t778_suit_signatures.gd` 补齐 `r2_p1_2_horseman_follow_vs_main` 中 `finale` 与 `holy_sword` 主伤段对不死蚩尤 6 件反伤（含精确反伤值、次数增量与勇者实扣 HP）及 `follow` 段 0 反伤断言；
  - 新增 `r3_p1_2_horseman_chiyou_reflect`：① 红宝石追加普攻打纯不死蚩尤 6 件佩戴者反伤为 0、勇者 HP 不变；② 同回合 4 段神圣剑（+1 段 `follow`）打同一不死蚩尤 6 件佩戴者仅前 3 段主伤触发反伤、第 4 段受每回合 3 次上限拦截、`follow` 为 0；③ 低最大生命目标（`mhp=1040`，`15% MHP=156` < `30%×30656`）受神圣剑主伤时反伤精确封顶在 `156`。
  - **去掉修复必红实测**：未合入 R3 代码修复前单跑 `tests/xiyou_tianqi_t778_suit_signatures.tscn` 明确失败：`FAIL r2_p1_2_horseman_follow_vs_main [true,25921.0,true,{},false,4,0,249029.0,false,1,0,7626.0,0.0]` 与 `FAIL r3_p1_2_horseman_chiyou_reflect [true,false,24831.0,false,1040.0,156.0,30656.0,0.0]`（`22/24`，退出码 1）；合入修复后复跑 `24/24` 退出码 0。

## R4 返修（针对小o R3 复核 2 项精确 P1）

### 1. P1-2 蚩尤反伤净伤口径（不把残血溢出伤害算进反伤）
- **根因**：`modes/xiyou/battle/battle_logic.gd:3083` 的 `horseman_strike` 只记录显示伤害 `r.hp = result.hpDamage`（未记实际净 HP 损失 `r.hp_loss`），且 `modes/xiyou/core/tianqi_suits.gd:1061`（`after_horseman_strike`）与 `:1089`（`after_apply` 普通直伤入口）均直接按 `r.hp` 展示值计算 30% 反伤，导致受击者无盾仅剩 10 HP 被高额溢出伤击倒时误按展示伤 30% 反伤（如 24,390 → 反 7,317，普通直伤 4,387 → 反 1,316）而非实际净掉血 10 HP 的 30%（即 3）。
- **改法**：
  - 在 `modes/xiyou/battle/battle_logic.gd` 的 `horseman_strike` 中于 `execute_hp_damage` 前记录 `hp_before := t.hp`，结算后写入 `r.hp_loss = maxf(0.0, hp_before - t.hp)`（与 `_apply:3861` 同口径），同时完全保留 `r.hp`／`r.record_hp`／`r.shown`／`r.popupQueue` 的原有显示伤害口径不变；
  - 在 `modes/xiyou/core/tianqi_suits.gd` 的 `after_horseman_strike` 与 `after_apply` 不死蚩尤分支统一优先读取 `r.hp_loss`（裸调夹具未传 `hp_loss` 时回退 `r.hp`），使四骑士直伤与普通直伤双入口均严格按实际净 HP 损失的 30% 结算反伤，不改其他已过关机制。

### 2. P1-5 四骑士被反伤击倒后立刻中止后续多段、多目标与追加普攻
- **根因**：`modes/xiyou/core/tianqi_horsemen.gd` 中 `holy_sword` 循环仅检查目标存活，结束后仍无条件执行 `_follow_up` 追加普攻；其余骑士多段／多目标循环（`finale`、`minion_sneeze`、战争 `fireworks`／`bomb`／`wave`／`crackle`、饥荒 `sea`／`landing`／`bankrupt`／`sword_rain`）亦缺少攻击者存活守卫，导致 1 HP 勇者首段被反伤击倒（`user_died=true`）后继续打出 `follow` 击倒仅存 1 名角色，令 `is_won()=true` 与 `is_lost()=true` 同时成立并被战斗场景优先判全灭。
- **改法**：
  - 参照普通多段停手守卫（`battle_logic.gd:3028`），在 `modes/xiyou/core/tianqi_horsemen.gd` 全面补齐攻击者存活检查（`if not u.is_alive(): break`）：覆盖 `perform`（`holy_sword` 循环及 `_follow_up` 调用前、`finale`、`minion_sneeze`）、`_follow_up` 入口守卫（`if u == null or not u.is_alive(): return []`）、`_war_perform`（`fireworks`／`bomb`／`wave` 内外双层循环及 `crackle` 循环）与 `_famine_perform`（内外双层循环）。

### R4 新回归断言与去掉修复必红验证
- 在 `tests/xiyou_tianqi_t778_suit_signatures.gd` 新增 2 项正式 `act` 回归：
  - `r4_p1_2_chiyou_net_hp_loss_no_overflow`：不死蚩尤 6 件佩戴者无盾仅剩 10 HP，分别受死亡骑士「神圣剑」主伤与普通敌人高额直伤溢出击倒，验证展示伤害口径不变（均 > 1,000）、`hp_loss == 10.0`、双入口反伤及攻击者实扣 HP 均精确等于 `3.0`；
  - `r4_p1_5_horseman_stop_on_reflect_ko`：① 1 HP 勇者对仅存 1 名穿不死蚩尤 6 件（30,000 HP）角色施放 1 段神圣剑（带追加普攻），主伤反伤击倒勇者后不触发 `follow`，角色存活且 `is_won()=true`、`is_lost()=false`；② 同动作 4 段神圣剑首段被反伤击倒后立刻停手（仅 1 条主伤命中、0 条 `follow`）；③ 同动作多目标 `finale` 首目标被反伤击倒后立刻停手（仅 1 条命中、其余 3 名队友满血未受击）。
- **去掉修复必红实测**：合入 R4 代码修复前单跑 `tests/xiyou_tianqi_t778_suit_signatures.tscn` 明确失败（`24/26`，退出码 1）：
  - `FAIL r4_p1_2_chiyou_net_hp_loss_no_overflow [false,24390.0,-1.0,7317.0,7317.0,false,4387.0,10.0,1316.0,1316.0]`
  - `FAIL r4_p1_5_horseman_stop_on_reflect_ko [false,1,1,24390.0,0.0,true,true,false,4,1,false,4,false]`
  合入修复后复跑 `26/26` 退出码 0。

## R5 返修（针对小o R4 复核 P1-6、P2-5、P2-6，cc 接手；Opus 5.5＋medium）

报告：`xiyou-design-docs/协作交接/核查报告/T778_复核R4.md`。P1 和两条 P2 这一轮一起改完。

### 1. P1-6 蚩尤反伤绕过首领生命锁（生存战锁血、七首之龙段底锁）
- **根因**：`tianqi_suits.gd` 的 `_apply_chiyou_reflect` 直接吸盾、扣攻击者 HP，没有经过首领锁血。
- **改法**：反伤改走 T793 七印额外扣血（`XTianqiQiyinEffects._lose_hp`）那条锁血路径，顺序也一样：先 `XTianqiQiyinDragonRun.hp_damage`（七首之龙段底锁），再 `XTianqiHorsemen.extra_loss`（生存战骑士留 1 点，混子之盾累计），最后吸盾扣血。没有另写锁血逻辑。单次封顶（15% 最大生命）和每回合 3 次照旧在锁之前算；锁后为 0 时仍算一次触发，但不扣血也不判死。结果分三栏记：`chiyou_reflect_planned`（计划反伤），`chiyou_reflect`（锁后结算，统计 `chiyou_reflect_dmg` 也改成记这个值），`chiyou_reflect_loss`（实际掉的 HP）。
- **回归断言**：
  - `r5_p1_6_chiyou_reflect_survival_lock`：天外裂生存战（死亡线）中，1 HP 勇者用神圣剑打蚩尤 6 件佩戴者。计划反伤大于 0，锁后为 0，勇者仍 1 HP，`is_won()=false`、`survived=false`。下一回合把勇者调到 50 HP 再打一次，锁后反伤和实扣都是 49，勇者停在 1 HP。
  - `r5_p1_6_chiyou_reflect_dragon_segment_lock`：小o 探针的场景。七首之龙在第一段底上方 1 HP（857,144）时普攻佩戴者，计划反伤 24，锁后 1，龙停在段底 857,143。
### 2. P2-5 骑士停扣血后，未受击的人被挂上标记
- **改法**：`tianqi_horsemen.gd` 的雷火弹（碎甲＋最大生命下降）、焰浪轰击（灼烧）、题海战术／上岸剑法（识破），在多段循环里用 `struck` 记下真正挨了打的人，收尾时只给这些人挂标记。
- **回归断言**：`r5_p2_5_horseman_marks_only_struck`。本体战中 1 HP 的骑士首击被反伤击倒，雷火弹、焰浪、题海三招各跑一遍。每招都只有 1 条命中，只有被打到的那 1 人有标记；雷火弹那一招里，其余人的 `mhp_down` 都是 0。

### 3. P2-6 打混子的反伤没算进混子之盾
- **改法**：和 P1-6 是同一处修复。`XTianqiHorsemen.extra_loss` 在瘟疫线会调用 `_shield_hit`，把锁后反伤记进盾的累计（口径和 T793 额外扣血一致：吸盾前的锁后值）。
- **回归断言**：`r5_p2_6_chiyou_reflect_plague_shield_acc`，复现小o 探针的场景。盾累计还差 1 点就碎（58,079／58,080），混子普攻只剩 1,000 HP 的佩戴者；反伤锁后 300，实扣 300，盾当回合碎（`broken_turn=turn`，累计清零）。

### 去掉修复必红验证
测试不动，把两个核心文件换回 `ee07f1de8` 的版本单跑，结果 `26/30`，退出码 1，红的正好是新加的 4 条，数字和小o 的复现一致：
- `FAIL r5_p1_6_chiyou_reflect_survival_lock [false,1,null,370.0,50.0,true,null,…]`：反伤 370，勇者被击倒，当场判胜
- `FAIL r5_p1_6_chiyou_reflect_dragon_segment_lock [true,1,82.0,82.0,null,24.0,857120.0,857143.0]`
- `FAIL r5_p2_6_chiyou_reflect_plague_shield_acc [1,300.0,null,300.0,-1,0,58079.0,58080.0]`
- `FAIL r5_p2_5_horseman_marks_only_struck {"bomb":[false,1,4,true],"sea":[false,1,4,true],"wave":[false,1,4,true]}`

两个文件恢复成修复版后复跑，`30/30`。

### 夹具备注
七首之龙夹具里，龙用测试自建的字面量直伤技能时，伤害在 `_apply` 中 `_damage_value` 之后变成 0，`execute_hp_damage` 收到的就是 0。这条入口和本单无关，没有深挖。断言改用龙的普通攻击（`Skills` 1 号），和小o 探针口径一致。字面量直伤为什么对龙出 0，我没核，只记在这里。

## 测试与校验结果（R5 返修后，本机前台跑，并发 2，未跑云端，未重跑 60 场）

- **没跑云端、没重跑 60 场的原因**：派单要求。全量云端由总装合批时统一跑。
- Godot 都通过 `07_开发环境/并行测试.py` 以 `--headless` 启动。Godot 4 的 headless 会自动用 Dummy 音频驱动，所以命令行里没有另加 `--audio-driver Dummy`。10 个场景全部退出码 0，合计 **944/944**：
  - `xiyou_tianqi_t778_suit_signatures`：**30/30**（R4 的 26 项加 R5 新增 4 项）
  - `xiyou_tianqi_horsemen_battle`：**154/154**
  - `xiyou_tianqi_t671_suit_signatures`：**14/14**
  - `xiyou_tianqi_suit_template`：**75/75**
  - `xiyou_tianqi_suit_cap`：**42/42**
  - `xiyou_tianqi_suit_fixed`：**40/40**
  - `xiyou_tianqi_ledger`：**86/86**
  - `xiyou_tianqi_ledger_p3`：**45/45**
  - `xiyou_tianqi_phase4_modules`：**86/86**
  - `xiyou_determinism`：**372/372**（西游档确定性）
- `03_转换工具/天启篇数据校验.py`：全部通过（退出码 0）
- `03_转换工具/测试天启篇数据校验.py`：223 项，OK（退出码 0）
- `07_开发环境/发行空壳.py check`：116 个脚本、1265 个函数齐全，另有原本就有的 `return true` 清单警告（退出码 0）
- `git diff --check`：通过
- **西游档零改动**：反伤改动只在 `_sig_active`（天启篇招牌套）里生效；两个锁入口不在七首之龙战或骑士战时原值返回；P2-5 只动骑士技能收尾。`xiyou_determinism` 372/372。

## 本分支提交

- `2d5906c1f` T778 实装2D十二套招牌套正式玩法（D340）、详情文案、单测与D271消融脚本
- `b4a8a4373` T778 补齐交付单（含12套详情探针、单测与D271五档消融报数）
- `12b4ffd14` T778 R1返修：修复4项战斗边界P1与P2-3并补全回归与交付单收口
- `c333afe99` T778 R2返修：修复P1-2四骑士机制追加普攻隔离并补全回归与交付单
- `3c2284530` T778 R3返修：补齐P1-2四骑士主技能直伤不死蚩尤反伤挂点并补全回归与交付单
- `ee07f1de8` T778 R4返修：修复P1-2蚩尤反伤残血溢出净伤口径与P1-5四骑士反伤击倒停手并补全回归与交付单
- R5 返修提交：见本分支最新提交（P1-6 蚩尤反伤走首领锁血路径，P2-5 骑士标记只挂受击者，P2-6 反伤计入混子之盾）
