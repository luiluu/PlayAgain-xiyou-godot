# 交付：luiluu/t773-c2

- 车道／工作者：T773 启封替代武器 C2／小A（Gemini 4 Neon + high，职级 P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-14 【小A·未经审查】T773 启封替代武器 C2：补齐余下 21 把破印兵器（共 24 把）、22～31 层掉落与 EV054 铸兵台（dev.待定）

- 依据：`00_项目管理/设计草稿/天启篇_专武撤除与替代武器_v0.2.md` 第三节、8.1、8.2 卡 C；D338、D339 卡 C2、D352（C1 三把样板数值不动留 T687）；基于 `main` `6910d1c7f`（dev.1078）。
- 玩家可见：启封篇补齐全部 24 把破印替代兵器（6 大流派方向 × 12 类武器各 2 把，同类异向）；22～27 层副本首领／深渊精英按层段掉落 65 级传说「试锋胚」，28～30 层守层者／深渊精英与 31 层德颜天守护者／超级 Boss 掉落 75 级不朽「破印阶」，30/31 层强敌掉落升阶材料「破印铁」；大厅人族首领 EV054 第 21 层解锁「铸兵」子页，支持以人道意志碎片定向铸造试锋胚，并以试锋胚＋人道意志碎片＋破印铁原地锻升为破印阶（保留已有吸取词条、宝珠与异化，吸取上限 1→2 槽）。
- 数据与实现：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/breaker_weapons.json`：补齐余下 21 把兵器（共 24 把，`complete: true`），保持 D352 三把样板（斩风、钝锋、赤铜指虎）数值不动；新增表外材料 `iron_item: 3411`（破印铁）、`directions`、`craft_trial`（21 层解锁、40 人道意志碎片）与 `upgrade`（30 人道意志碎片＋6 破印铁）配置化定价；全部武器系数与参数为整数（附则 E）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_breaker_weapons.gd`：新增表外物品「破印铁」（`Items:3411`）与冰系持续伤状态「冻伤」（`States:10961`）（均仅 `XTianqi.active` 可见）；实现全部 21 把新兵器固有特效（飞蝗暗镖、掠影刃急影、连珠弩冷箭、裂山槌蓄势、破城高耗穿防、轰雷筒奇数溅射顺延、贯岳单段/蓄势穿防、断息残血斩杀回能、沉铁剑灰印禁暴转伤＋残血穿防、开膛斧损血增伤＋击倒下回合穿防、余烬枝异常减抗＋持续伤、万象残页换系增伤返耗、燃霜火冰取优弱点增伤＋灼烧/冻伤、千针匣减益计数增伤＋延回合、点星铳星标全队命中暴伤、无声录沉默/普攻防御援护＋普攻回蓝、清净杖普攻算技能驱散＋辅助返蓝、压阵枪生命/周期护盾/持盾增伤、穿云弩受疗护盾增幅＋护盾附加稳定伤受主攻上限封顶、镇海杵生命/全队扣血护盾、铁壁护腕双防/高血自动反击回血）；所有伤害增幅归入既有五池（①技能/全伤池 `normalAdd`、③伤害加成池 `finalAdd`、④爆伤池 `criticalAdd`），无视防御归入 `XTianqiLedger.def_ignore_summary` 总上限，派生攻击均走 `horseman_strike`＋`deriving` 守卫，不触发再释放、不自触发、不占黑印 5 招、不破 `EQUIP_EXTRA_HITS_CAP=1`；补齐 22～31 层掉落与 30/31 层破印铁发放、EV054 定向铸造与事务回滚原地升阶。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/drop_table.json`：新增 `breaker_drop` 段，按层段与流派分摊 22～27 层试锋胚、28～30 层守层者/精英与 31 层德颜天 7 位守护者/超级 Boss（125/126/816/817/818/830/831）及守层者女娲（467）破印阶，以及 30/31 层破印铁掉落。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_secrets.gd`：大厅 EV054 菜单新增 21 层解锁「铸兵」子页，接入定向铸造试锋胚（6 方向分组）与原地破印升阶（预览吸取/宝珠保留与材料余量、事务回滚）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_gear.gd`：`borrowed_base()` 补认 `item.has(XTianqiBreaker.FIELD)`，防止所借原版底模落入 `skill_rework.json["gear"]` 时误覆写破印兵器 `meta` 导致底子归零。
  - 公共战斗与数据口极薄调用（全部加 `XTianqiBreaker.on()`／`XTianqi.active` 守卫，西游档零改动）：`core/xdb.gd`、`core/actor.gd`、`core/battler.gd`、`core/damage.gd`、`core/tianqi_ledger.gd`、`core/tianqi_element_effects.gd`、`core/tianqi_qiyin_effects.gd`、`core/tianqi_qiyin_rule.gd`、`battle/battle_logic.gd`。
  - `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：补全 24 把结构硬校验（24 把、12 类各 2 把、6 方向各 4 把、同类异向、全库＋七印零重名、`base_id` 合法、全整数系数、材料引用有效）与 `drop_table.json` `breaker_drop` 段 6 方向覆盖校验。
  - 单测：`tests/xiyou_tianqi_breaker.gd` 适配 24 把魔攻底模与双材料升阶（434/434）；新增 `tests/xiyou_tianqi_breaker_c2.gd`／`.tscn`／`.gd.uid`（89/89），覆盖全部 21 把机制、6 大方向七印克制、22～31 层掉落、EV054 全流程与事务回滚、48 份 `XHelpCard.detail_rows` 玩家详情探针、T687 全 24 把装配结算与西游档零改动。

## 验收逐条核对（设计稿 8.2 卡 C 五条硬验收）

1. **样板先行与 24 把结构硬校验**：通过。沿用 C1 样板（斩风、钝锋、赤铜指虎数值按 D352 未动）铺齐 24 把；`天启篇数据校验.py` 机检确认共 24 把、`wtypeId 1～12` 各恰好 2 把、6 方向各恰好 4 把、同类两把方向互异、与 `Weapons.json` 及 13 把七印武器全库零重名、固有特效全部归入既有五池与既定通道。
2. **装备攻次 +1 统一上限验证**：通过。`xiyou_tianqi_breaker.tscn`（434/434）全过，含 `EQUIP_EXTRA_HITS_CAP=1`、斩风＋红印＋连击＋特性 34 不叠加、以及伏黑甚尔／渡鸦／哈基米／黄泉回归。
3. **双阶数值边界与原地升阶**：通过。全 24 把试锋胚 65 级传说（5 词条／1 槽吸取）、破印阶 75 级不朽（6 词条／2 槽吸取），底子严格低于 80 级神话七印武器；EV054 铸兵台原地升阶保留已有吸取词条／宝珠／异化，补第 6 条不重复随机词条，吸取上限 1→2 槽，破印阶显示斜角球框，缺材料事务回滚不吞料。
4. **22～31 层投放与七印克制机制验证**：通过。22～27 层副本首领／深渊精英按层段覆盖全部 6 方向试锋胚；28～30 层守层者／深渊精英及 31 层德颜天 7 位守护者/超级 Boss（125/126/816/817/818/830/831）与女娲（467）覆盖全部 6 方向破印阶；30/31 层强敌掉落破印铁（3411）；6 大方向核心克制（灰印沉铁剑／钝锋、默印无声录／清净杖／赤铜指虎、白印清净杖驱散／千针匣／燃霜／余烬枝、震印镇海杵全队护盾、黑印连珠弩不占 5 招额度、殉印压阵枪／穿云弩／铁壁护腕）全部通过实测。
5. **汇入 T687 复量准备就绪**：通过。`xiyou_tianqi_breaker_c2.tscn` 中 `_t687_readiness()` 使用 `c_tier.gd` 同口径装配全部 24 把破印阶并运行战斗与 `XDamage.preview_detail`，24/24 出伤正常且 `XTianqiLedger.violations` 为空；下方附 T687 复量新基线输入清单（不提前调怪）。

## T687 复量新基线输入清单

- **总体口径**：与卡 B（7 槽、12 进攻特效上限、传说起 1～3 槽吸取）合入后，T687 必须废弃 v0.17 的旧纸面估数，按新配装基线统一重算进攻面、总涨幅、超÷弱≤3.5 与「不死队」防守对照；本单不提前调怪。
- **D352 保留项**：斩风（+1 攻次／6 段 +12%）、钝锋（禁暴必中／10% 暴击转 3% 上限 25%）、赤铜指虎（普攻算技能／回 10 TP + 5% MP）数值未改，统一留 T687 复量标定。
- **需重点标定项**：
  - **穿云弩（`chuanyunnu`）**：护盾附加稳定伤害起点数为 `shield_pct=25`（当前护盾 25%）、`atk_cap_pct=50`（上限自身主攻 50%，并同乘天启档位出伤倍率 `XTianqiCombat.damage_mult`），留 T687 按护盾流实测标定。
  - **全 24 把破印兵器起点数清单（6 方向 × 12 类，试锋胚 65 级传说 5 词条/1 槽吸取，破印阶 75 级不朽 6 词条/2 槽吸取，全部为整数系数）**：
    1. 连段与追击：斩风（剑）、飞蝗（暗器，15% 暗镖×2）、掠影刃（匕首，急影 3% 敏/4% 伤×4 层）、连珠弩（弓弩，70% 冷箭×2）
    2. 重击与蓄势：裂山槌（钝器，蓄势 +20% 伤/+15 TP）、破城（斧，高耗无视 12% 防/+15% 伤）、轰雷筒（枪械，奇数 +18% 伤/25% 溅射）、贯岳（矛，单段或蓄势 +18% 伤/无视 12% 防）
    3. 无暴破甲与斩杀：钝锋（太刀）、断息（匕首，<35% 血 +20% 伤/击倒回 15% MP + 15 TP）、沉铁剑（剑，禁暴转伤上限 +25%/<40% 血无视 10% 防）、开膛斧（斧，每损 15% 血 +4% 上限 20%/击倒下回合无视 15% 防）
    4. 元素共鸣与异常：余烬枝（法杖，异常对应系 −10% 抗/持续伤 +15%）、万象残页（书，换系 +15% 伤/返耗 15%）、燃霜（太刀，火冰取优弱点 +15%/35% 挂 2 回合灼烧或冻伤）、千针匣（暗器，每减益 +5% 上限 20%/技能延 1 回合）
    5. 普攻特化与战术回转：赤铜指虎（拳套）、点星铳（枪械，星标 2 回合全队命中 +10%/暴伤 +15%）、无声录（书，沉默或普攻防御援护最低血队友 6% HP + 8 TP/普攻回自身 10% MP）、清净杖（法杖，普攻算技能 50% 驱散/辅助返蓝 12%）
    6. 厚血承伤与援护：压阵枪（矛，生命 +10%/开战及每 3 回合 8% 护盾/持盾 +12% 伤）、穿云弩（弓弩，受疗与护盾 +10%/护盾 25% 附加伤上限主攻 50%）、镇海杵（钝器，生命 +10%/全队扣血施加自身 5% 护盾 2 回合冷却）、铁壁护腕（拳套，双防 +10%/>50% 血受击反击 80% 普攻并回 5% 血×2）
- **定价占位（可配置）**：EV054 定向铸造试锋胚 40 人道意志碎片；原地升阶 30 人道意志碎片＋6 破印铁（3411）；30 层强敌掉 1～2 破印铁、31 层强敌掉 2～3 破印铁。

## 验证与测试

- **没跑云端**：本单按小A派单红线不跑云端 CI，全部在本机前台逐项跑完专项、C1 回归、西游档确定性、EV054 商店、全武器吸取、七印效果与底子回归、发行空壳、数据校验与交付自检（全部带 `--audio-driver Dummy`）。
- 实测通过清单：
  - `res://tests/xiyou_tianqi_breaker_c2.tscn`：**89/89**（21 把新机制＋6 方向七印克制＋22～31 层掉落与破印铁＋EV054 铸兵台全链路与事务回滚＋48 份 `XHelpCard.detail_rows` 详情探针＋T687 24 把装配结算＋西游档零改动）
  - `res://tests/xiyou_tianqi_breaker.tscn`：**434/434**（24 把双阶生成/底子/吸取槽/低于七印＋C1 攻次封顶含甚尔/渡鸦/哈基米/黄泉＋黑闪/反击/流萤＋升阶 300 轮＋西游档隔离）
  - `res://tests/xiyou_determinism.tscn`：**372/372**（西游档确定性零回归）
  - `res://tests/xiyou_tianqi_gongfa_shop.tscn`：**42/42**（大厅 EV054 商店回归）
  - `res://tests/xiyou_t771_weapon_rework.tscn`：**137/137**（卡 A 专武撤除与 EV054 回归）
  - `res://tests/xiyou_tianqi_weapon_absorb.tscn`：**81/81**（卡 B 全武器吸取联动回归）
  - `res://tests/xiyou_tianqi_qiyin_effects.tscn`：**71/71**（七印效果与持续伤回归）
  - `res://tests/xiyou_tianqi_t794_qiyin_base.tscn`：**16/16**（`borrowed_base` 底子保护回归）
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：退出码 0（全部通过）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（116 个脚本，1263 个函数都有）
  - `python3 03_再刷重制_Godot/07_开发环境/选测.py main --list`：已列示，命中 `battle_logic` / `battle` / `game` / `tianqi_data` 相关场景；关键相关场景已全部在前台逐条跑通，余下整轮留总装合批云端选测。

## 交接板

- 下一步：由协调方派小o（gpt-6.2-sol high）换家核查 `luiluu/t773-c2`；核过并入后，卡 A/B/C 全部齐活，即可进入 T687 拆旧顶＋全角色复量（带 24 把破印兵器新基线）。
- 用户试玩说明：启封档 21 层起可在大厅人族首领 EV054「铸兵」处定向铸造 24 把 65 级试锋胚，或以试锋胚＋人道意志碎片＋破印铁原地锻升为 75 级不朽破印阶（保留吸取词条与宝珠）；22～27 层副本首领/深渊精英掉落试锋胚，28～31 层强敌掉落破印阶，30/31 层精英掉落破印铁。
- 需要用户决定：无（数值起点数与穿云弩系数留 T687 复量阶段统一标定）。

## 进度账

- 启封替代武器（T773 卡 C）：C1 样板（3 把）→ C2 全铺（24 把＋22～31 层掉落＋EV054 铸兵台＋校验与单测全绿），100% 完成待换家核查。

## 可优化（流程／工具／效率）

- 已做：将 `XTianqiGear.borrowed_base(item)` 扩展至覆盖破印兵器（`item.has(XTianqiBreaker.FIELD)`），根治所借原版武器底模落入 `skill_rework.json["gear"]` 时覆盖 `meta` 导致攻防归零的潜伏隐患（关闭 `QIYIN_OWN_NOTE` 可回退，已由 `xiyou_tianqi_t794_qiyin_base` 16/16 与 `xiyou_tianqi_breaker` 434/434 验证）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiBreaker.act_end` | 3 处（`git grep -nE 'XTianqiBreaker\.act_end\s*\(' -- '*.gd'`） | 调用方 3 处逐处结论：`battle_logic.gd` 改为 `logs.append_array(XTianqiBreaker.act_end(self, started, skipped))` 接收派生战斗日志；`tests/tianqi_qiling.gd` 与 `tests/tianqi_qiling_words.gd` 仍用单参 `act_end(lg)`，新签名提供默认参数 `started := true, skipped := false` 完全向后兼容。 |
| `XTianqiBreaker.damage_ops` | 1 处（`git grep -nE 'XTianqiBreaker\.damage_ops\s*\(' -- '*.gd'`） | 调用方 1 处逐处结论：`core/actor_damage_hooks.gd:63` 唯一生产调用方，全部返回 `op == "add"` 归入既有五池（`normalAdd`/`finalAdd`），西游档与开关关时返回 `[]`，不新开乘区。 |
| `XTianqiBreaker.upgrade` | 1 处（`git grep -nE 'XTianqiBreaker\.upgrade\s*\(' -- '*.gd'`） | 调用方 1 处逐处结论：`core/tianqi_secrets.gd` 铸兵台与单测调用；改为先校验与试填第 6 条词条再扣材料，异常时完整回滚元数据与名称不吞料。 |
| `XTianqiGear.borrowed_base` | 5 处（`git grep -nE 'borrowed_base\s*\(' -- '*.gd'`） | 调用方 5 处逐处结论：`tianqi_skills.gd:670` 与 `tianqi_gear.gd:1487` 及测试；扩认 `item.has(XTianqiBreaker.FIELD)` 只跳过破印兵器走原版 `gear_view`/`elem_amp_view`，七印与普通装零变化（`xiyou_tianqi_t794_qiyin_base` 16/16 全过）。 |
| `XTianqiLedger.def_ignore_summary` | 6 处（`git grep -nE 'def_ignore_summary\s*\(' -- '*.gd'`） | 调用方 6 处逐处结论：`core/damage.gd:550` 生产口与专项单测；仅并入 `breaker_ign` 进 `minf(cap, ...)` 总上限，未穿破印兵器或西游档时 `breaker_ign == 0.0` 零影响。 |
| `XTianqiSecrets.ev54_menu` / `run_ev54` | 9 处 / 3 处（`git grep -nE 'ev54_menu\s*\(\|run_ev54\s*\(' -- '*.gd'`） | 调用方 12 处逐处结论：仅在 `XTianqiBreaker.on(s)` 时追加「铸兵」入口，不改既有「修习功法／传承法宝／神武装备／深渊秘传」标签与顺序；`xiyou_tianqi_gongfa_shop` 42/42 与 `xiyou_t771_weapon_rework` 137/137 全部通过。 |
| `XTianqiElementEffects.dot_record` / `tick_dot` | 14 处 / 7 处（`git grep -nE 'dot_record\s*\(\|tick_dot\s*\(' -- '*.gd'`） | 调用方 21 处逐处结论：`dot_record` 仅乘 `XTianqiBreaker.dot_mult(src)`（未穿余烬枝或西游档恒 1.0）且仍受 5% 上限；`tick_dot` 末尾仅结算挂有 `ST_FROSTBITE`（10961）的单位，无该状态直接返回。 |
| `XTianqiQiyinEffects.plague_tick` | 2 处（`git grep -nE 'plague_tick\s*\(' -- '*.gd'`） | 调用方 2 处逐处结论：在既有 `dot_dealt_pct` 加法槽中叠加 `XTianqiBreaker.dot_bonus_pct(src)`（未穿余烬枝恒 0），不改变原有公式结构（`xiyou_tianqi_qiyin_effects` 71/71 全过）。 |
| `XTianqiQiyinRule.start_turn` | 4 处（`git grep -nE 'XTianqiQiyinRule\.start_turn\s*\(' -- '*.gd'`） | 调用方 4 处逐处结论：仅在献祭／星坠对我方造成机制扣血后调用 `XTianqiBreaker.on_party_mechanic_loss(logic)`，未穿镇海杵返回 `[]`，不改原有扣血与日志。 |
| `XBattler.shield_effect_bonus` | 29 处（`git grep -nE 'shield_effect_bonus\s*\(' -- '*.gd'`） | 调用方 29 处逐处结论：末尾加 `XTianqiBreaker.shield_effect_bonus(self)`（未穿穿云弩或西游档恒 0.0），与原有真气金身／流萤装甲同口径叠加。 |
| `XDB.rec`／`XActor.param_rate`／`XActor._sparam_now`／`XDamage._calculate`／`XBattleLogic`（`setup`／`_start_turn_body`／`end_turn`／`pay_skill_cost`／`item_hit`／`grant`） | 核心热路径薄调用 | 所有新增调用均在 `XTianqiBreaker.on()`／`XTianqi.active` 守卫下执行，未佩戴对应破印兵器或西游档均直接短路返回中性值（0／1.0／原列表／空数组）；`xiyou_determinism` 372/372 全过验证西游档零差异。 |

## 我不同意的地方

1. **穿云弩护盾附加稳定伤害的量级防爆**：设计稿仅写「按自身攻击力设合理上限防纯血爆表」，但天启篇角色攻击力在进入伤害计算前须乘天启档位出伤倍率 `XTianqiCombat.damage_mult(a, b)`（含 `K`）。若护盾附加稳定伤害直接取 `min(护盾×25%, 攻击×50%)` 而不乘 `damage_mult`，在缩血环境下会绕过 `K` 造成数值爆表。本单已统一乘 `XTianqiCombat.damage_mult(a, b)`，与直伤同量级；起点系数（25%／上限主攻 50%）已登记至 T687 复量清单待标定。
2. **破印兵器底模免受 `skill_rework.json["gear"]` 改写**：C1 仅在 `elem_amp_view` 放行破印兵器，未在 `XTianqiGear.borrowed_base` 放行；铺开 24 把后，所借原版底模中 1089／1362／1564 命中 `skill_rework.json["gear"]`，导致 `stat_list` 视图攻防归零。本单直接在 `XTianqiGear.borrowed_base` 统一放行 `item.has(XTianqiBreaker.FIELD)`，彻底根治此类底模冲突。

## 本分支提交

- `1c8a84d4d` T773 启封替代武器 C2：补齐 21 把破印兵器（共 24 把）、22～31 层掉落与 EV054 铸兵台
- 本提交：补充 `tests/xiyou_tianqi_breaker_c2.gd.uid` 与交付单 `00_项目管理/交付/luiluu_t773-c2.md`
