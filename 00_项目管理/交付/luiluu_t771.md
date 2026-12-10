# 交付：luiluu/t771

- 车道／工作者：T771（启封撤专武：切断来源并迁移招牌机制，设计稿卡 A）／cc（Opus＋medium）
- 状态：可合并
- 依据：`00_项目管理/设计草稿/天启篇_专武撤除与替代武器_v0.2.md` 第八节卡 A，D338、D339；公共规矩 v1.8。

## 变更记录草稿

## 2026-12-10 【cc·未经审查】T771 启封不再产出角色专武，招牌机制改成角色自带（dev.待定）

- 玩家可见：启封里不再出现角色专武，相关角色的招牌效果改成自己就会；人族首领的「法宝与专武」改名「传承法宝」。
- 停产 75 把专武（利姆露 W93 照旧），连同 27 种图纸碎片、24 张配方。总闸在 `XState.gain_gear`／`item_gain_blocked`，另在掉落行、商店、配方、初始装备、事件弹窗各挡一道，新文件 `modes/xiyou/core/tianqi_weapon_rework.gd`。
- 招牌机制：双持和招牌普攻走代码，其余在 `skill_rework.json` 新增的 `tune.T771` 层；旧专武增伤钩子由这一层清掉。
- 旧专武吸取（技能 10455）和七印专武刻印停用。一护 5 张地图核过，推进条件没有一处要斩月。
- 回退：`XTianqiWeaponRework.RETIRE_EXCLUSIVE_WEAPONS = false` 再调 `XTianqiSkills.reload_table()`，整套回到改前（例外：商店未解锁提示、免疫折算的武器号表是直接改数据，代码都不靠它们做判断）。
- 验证：专项 `xiyou_t771_weapon_rework` 95/95；相关场景见下；没跑云端。

### cc 暂定、待 Kyo 过目

| 项 | 现在的值 | 改在哪 |
| --- | --- | --- |
| 白晶晶骨毒多叠一层 | 25%（原专武 20%／30%／50%） | `tune.T771.actors.76` |
| 麒麟星三誓连放 | 25%（原 20%，戴专武 30%） | `tune.T771.actors.142` 与技能 10109 卡面 |
| 病娇斩杀线 | 生命低于 25%（原戴专武 35%） | `tune.T771.skills.10020` |
| 刘备、张三丰双持 | 35 级起 | `INNATE_LEVEL`（`tianqi_weapon_rework.gd`） |
| 刘备、张无忌、夏娜、李逍遥、白晶晶招牌普攻 | 35 级起 | 同上 |
| 甘雨普攻 | 1 级起「轻击·流天箭术」7222 | `GANYU_LEVEL`、`ATTACKS` |
| 甘雨双系 | 7222 加寒冰、7223～7226 加物理，取对敌人更有利的一系，不加增伤 | `tune.T771.skills` |
| 金蝉子 | 学会佛陀真身（40 级）后，开局真身 2 回合 | `tune.T771.actors.29`、`skills.692` |
| 十三娘 | 独穹 V／MAX 放完必追同级夜瞳一次 | `tune.T771.actors.78` |
| 紫霞溅射 | 第 3 段命中后，其余每个敌人吃这一段实际伤害的 50%；单体不加 | `SPLASH_RATE`、`SPLASH_SEGMENTS` |
| 狗灵儿开封失败（Map139 EV6） | 原给 1687（停产），改成退回未开封的剑 1577，龙鳞照扣 | `EVENT_SWAP` |
| 天虎令初始武器 | 练习剑（2） | `PLAIN_WEAPON` |

### 卡 A 5 条硬验收

1. 零产出 ✓：75 把逐把发放都挡；全部敌人的掉落行扫过没有；17 个招募公共事件、流萤招募、配方（含「已学会」）、EV54 货架、初始装备、刻印各有断言。W93、普通武器、同号防具照给。EV54「传承法宝」剩 12 件法宝，法宝一件没少。
2. 一护剧情 ✓：用真实事件页从 Map043 EV22 一路跑到 Map234 EV22（含 Map045、116、213），全程没有斩月，变量、自开关、卍解物品、技能 10513 都照样推进。只管刷孔／合武器的 5 个事件启封不出，3 个事件里问斩月的台词换掉。战斗在专项里按打赢算，没实打。
3. 12 名机制 ✓：双持、普攻、双系、开局真身、骨毒（抽 400 次）、夜瞳、连放、斩杀线、溅射各有断言；合并后的表里专武钩子扫描为空。
4. 10455、旧吸取、刻印停用 ✓，没加老档代码。
5. 西游档 ✓：专项里专武照拿、配方／商店／掉落／吸取／一护事件不变；`xiyou_determinism` 372/372、`xiyou_dual_exclusive` 126/126、`xiyou_liuying`、`xiyou_troop_events` 等通过。

### 偏离设计稿的地方

- 紫霞溅射做成了真溅射，**没动伤害公式**：命中时只记账，行动收尾按定数扣血。所以溅射不暴击、不过敌人防御抗性、不触发命中类效果，也不计进七印的追加击倒窗口。
- 甘雨：设计稿写普攻是「重击」，但 7223 要 50 TP，当普攻放不出来，沿用现行的 7222。
- 配方设计稿漏了 188「毒吻*极」，同族补上；图纸碎片也按同族补全。
- Map139 狗灵儿事件设计稿没提，按上表处理。
- 表里旧专武钩子的底表行留着没删（回退用），由 `tune.T771` 盖掉。

### 和谁静默交互（改到公共快路的地方）

| 改动 | 会碰到谁 | 说明 |
| --- | --- | --- |
| `XState.gain_gear` 早退 | 任何「发完装备就取 `s.gear` 最后一件」的代码 | 查过 `modes/` 全部写法：流萤 `_equip_base` 会踩到，已在招募处避开；`fest_ring`、`rimuru` 取的是防具不受影响 |
| `XActor.absorb_owners` 启封恒空 | **T772（吸取）** | T772 若还用 `absorb_owners`／`can_absorb` 判启封能不能吸取，会得到「都不能」。两张单独都过、合起来吸取失效，合批时重点看 |
| `XActor.replace_attack_objects` 加一条自带普攻 | T766 李逍遥合批 | 排在装备之后、技能之前；启封李逍遥 35 级起普攻恒为 10753。T766 合批只认西游档，不撞 |
| `XActor.slot_type` 自带双持 | 换装、卸装缓存、双持专武只留一把 | 只在原本不双持时改成双持；等级不够就回单持，第二把退回背包（走原有卸装） |
| `XTianqiSkills.after_apply`／`end_action` | 所有改行动收尾的卡 | 只对紫霞的 2774／2399 记账，别人零开销只多一次判断 |
| `tune.T771` 叠在最后 | 以后再加 tune 层、或改 actors 70／76／104／142／148／150／156 的 `conds`／`on_hit`／`follow` 的卡 | 数组整段替换：底表或更早的 tune 改了这几行，会被 T771 盖住、不报错 |
| `XTianqiQiyinEffects.mark_of` 不认刻印 | T772 动 `tianqi_qiyin_*` | 刻印标记当没有 |

## 交接板

- 下一步：与 T772 合批时跑一次吸取相关专项，重点看上表 `absorb_owners` 一条。
- 用户试玩说明：启封开新档后，招募、打怪、打造、商店都不会再拿到角色专武；甘雨 1 级、刘备等 5 人 35 级起普攻变成招牌普攻。
- 需要用户决定：上面「cc 暂定、待 Kyo 过目」小表，按默认继续。

## 进度账

- 无

## 可优化（流程／工具／效率）

- 建议：`xiyou_tianqi_deck_phys_amp` 的 `p3_conv_plus_orig_phys` 首轮红过一次（火系伤害是 0），之后三次全过；猜测是守层者随机到火免疫，没深查。
- 建议：`tests/xiyou_tianqi_skills` 等拿专武当样本测表机制的段，等专武确定不回来后换成法宝样本，就不用再开回退开关。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XState.gain_gear` | 调用方 33 处（`git grep -nE '[^[:alnum:]_]gain_gear[[:space:]]*\(' -- '*.gd'`，不含测试） | 33 处逐处结论：只有启封、数量为正、号在停产表里才挡；发完取最后一件的几处见上表 |
| `XState.item_gain_blocked` | 调用方 3 处（同上换名） | 3 处逐处结论：入包、天启篇显示端过滤，口径一致 |
| `XActor.absorb_owners`／`is_absorb_actor`／`has_absorb_weapon` | 调用方 5／2／2 处（同上换名） | 9 处逐处结论：启封一律空／假；西游档结果不变（`xiyou_affix_absorb` 82/82） |
| `XActor.slot_type` | 调用方 1 处 | 1 处逐处结论：`is_dual_wield`，178 哈基米仍排除 |
| `XActor.replace_attack_objects` | 调用方 4 处（含两处 super） | 4 处逐处结论：`attack_skill_id` 取第一个，装备的优先级不变 |
| `XActor.init_equips` | 调用方 1 处 | 1 处逐处结论：建角色时，只换停产号 |
| `XCrafting.known` | 调用方 2 处 | 2 处逐处结论：列表显示与学会判断，启封专武配方为假 |
| `XBattleLogic.drop_chances` | 调用方 2 处 | 2 处逐处结论：掉落掷点、异化装备挑本体，都不再出专武 |
| `XTianqiQiyinEffects.mark_of` | 调用方 37 处（不含测试） | 37 处逐处结论：只有刻印标记变成空，毕业武器、套装、神器标记不变 |
| `XTianqiSkills.data`／`after_apply`／`end_action` | 见交付自检粗数（同名的别的类很多） | 调用处都不用改：读表多叠一层 T771；后两个只对紫霞剑气多做事 |
| `MVEventCore` 127、101 | 地图与战斗事件共用 | 西游档走原路；启封停产专武不弹「获得」、一护三个事件换台词 |
| `MVEvent._is_hidden_event` | 调用方 2 处 | 2 处逐处结论：只多藏 5 个一护刷孔／合武器事件，只在启封 |
| `XLiuying.recruit`、`XTianqiSecrets.ev54_*` | 招募与 EV54 商店 | 只在启封少一把武器／一行字、菜单改名 |
| 发行空壳特例 | `07_开发环境/发行空壳特例.json` 加 3 条 | 不加的话发行包里西游档初始武器会变成没有 |

## 测试

- 本机（`--headless --audio-driver Dummy`，`并行测试.py --jobs 2`）：`xiyou_t771_weapon_rework` 95/95。相关场景挑了 61 个，首轮 52 个过、9 个红。红的里 8 个是旧断言写死「启封有专武」，已改；1 个是上面说的偶发。9 个改后重跑全过。没再整批重跑其余 52 个（之后只改了测试、发行空壳、天虎令初始武器判断和台词判断顺序）。
- 改了断言或夹具的旧测试：`xiyou_affix_absorb`、`xiyou_t777_worn_first`、`xiyou_tianqi_gongfa_shop`、`xiyou_ui_skin_card_n`；`xiyou_tianqi_growth_count`、`xiyou_tianqi_join_gifts`、`xiyou_tianqi_ring_style`、`xiyou_tianqi_skills` 有段落拿专武当样本测别的机制，那几段开回退开关跑。
- `语法检查.py` 0 个问题；`天启篇数据校验.py` 0；`发行空壳.py check` 0；`工具回归.py` 通过。
- 没跑云端：派单写明由总装合批统一跑全量。`选测.py HEAD --list` 列得很长，没全跑，可能还有别的旧测试写死启封专武。
- 没做：真窗口实玩没测。

## 文字（待小A 审）

- 技能卡面 9 条：692、2774、2399、2864、5848、10556、10753、10720、10109（`tune.T771.skills`）。
- 一护台词 8 句（`tianqi_weapon_rework.gd` `MESSAGES`）、「传承法宝」及其未解锁提示（`secret_books.json`）。

## 本分支提交

- a92feb44f WIP：来源停产、机制改自带、专项
- 收尾提交：旧测试改口径、发行空壳、交付单

## R1 返修（小o 核退回 P2×3＋P3×1，本单配 Sonnet＋medium）

- 已把 main（dev.1072，含 T681／T764／T783）合进本分支。冲突三处（`skill_rework.json`、`tianqi_skills.gd` 与 `天启篇数据校验.py` 的 tune 键序）都留两边，叠序 `…T645 → T783 → T771`。
- P2-1 星级仓库：`XStarWarehouse.withdrawable_gear` 在启封档不列停产专武，`withdraw_gear` 直接拒绝，原物留在仓库；西游档照常列、照常取。专武带「不可存放」标记正常存入走不通，测试直接往共用仓库文件里放一件。
- P2-2 深渊商人：`XTianqiMerchant.bodies`（寻宝、珍藏共用本体候选）排除停产武器，`draw` 抽中后再守一道（停产就报「装备生成失败，未扣除点数」）；西游原货架（`XAbyssMerchant`）没动。
- P2-3 紫霞溅射：`XTianqiWeaponRework.splash` 改走 `BattleLogic.horseman_strike`（正常 `execute_hp_damage` 入口，过七首之龙段底、护盾、生存锁血），不再碰 `_lose_hp`；七印本身的 `_lose_hp` 没动。旁敌每段溅射只结算一次，主目标被第三段打死照样溅射，溅射自己不触发溅射。
- P3-1：2774／2399 的 T771 卡面去掉「必中」、保留「第三段命中后…一半伤害」，命中口径跟 T783（物理命中）一致。
- 专项 `xiyou_t771_weapon_rework` 116/116（新增 21 条）。改坏验证：去掉仓库过滤 → 3 条红；去掉商人候选过滤 → `r1m_bodies_treasure` 红；溅射改回 `_lose_hp` → 3 条红；卡面加回「必中」→ 1 条红。相关场景 `xiyou_star_warehouse`／`xiyou_merchant29`／`xiyou_t621_merchant`／`xiyou_tianqi_affix_roll`／`xiyou_tianqi_skills`／`xiyou_tianqi_qiyin_dragon_run`／`xiyou_tianqi_random` 全过，`天启篇数据校验.py` 通过。没跑大选测与云端。商人「成交再守一道」只有候选过滤被单独测到，守卫本身和候选过滤叠着，未单独做改坏。
- **发放口清单**（不经 `XState.gain_gear` 直接 `register_gear`／`gear.append`）：
  - 已守：星级仓库取出（`star_warehouse.gd`）、天启篇深渊商人（`tianqi_merchant.gd`）。
  - 西游原货架 `abyss_merchant.gd:436`：西游档货架，启封档走天启篇货架；`ENABLED` 回退为原三档时池子里仍有停产武器，属开关回退行为，未改。
  - 本档仓库 `warehouse.gd`：只存取本档已有的装备，不产生新件。
  - 异化 `alienation.create`、`tianqi_alien_gear.create`：本体来自已过滤的 `drop_chances` 与固定池，复核认可；入口本身不拦，调用方传停产号会发，目前无此调用。
  - 抱剑喵铃练习剑 `cat.gd`、云裳订单 `grant_spec`、七印装备 `tianqi_qiyin_equip.give`、天启篇奖励 `tianqi_rewards._give`、魔冠 `demon_crown`：发的都不是停产专武（练习剑／复制已有实例／七印自生成物）。
  - 换武器、换装（`equipment.gd`、各角色 `s.gear.append(worn)`）只是换下的旧件放回背包，不新增。

## R2 返修（小o 复核 R1 退回 P2×2＋P3×1，本单配 Sonnet＋medium）

- 只动紫霞溅射（`XTianqiWeaponRework.splash`）。核对过：T599 器灵的 `qiling_strike` 与 `horseman_strike` 是同一套写法，没有更合适的「现成派生扣血入口」，所以没换入口，只在 `splash` 外面补三处，没有在 `horseman_strike` 里打补丁。
- P2-5：新增 `splash_pool`，候选走群攻同款过滤（`XTianqiHorsemen.filter_targets` 混子全体嘲讽、`XTianqiPlagueAlien.filter_targets` 按群攻 scope 过滤），再去掉主目标。嘲讽期间溅射只剩混子，小弟打不到。
- P2-4：溅射整段套 `XTianqiWeakAffix.push_kind(DERIVED)`（弱者词条现成的派生标记，也让词条不把溅射记成直接命中），另加 `XTianqiWeaponRework.deriving`，因为词条关着时没有行动帧，标记不生效；`tianqi_horsemen.hp_damage` 的「打过混子」记号把它和 `not_own_action` 并列判断。混子之盾累计、承伤倍率、段底、护盾、锁血照过，只是不消耗不服、不触发失控。
- P3-2：溅射行按实际扣血记（`r.hp`／`record_hp`／弹字都用扣前扣后之差，1 HP 旁敌记 1）；盾全吸收（0 伤害）的行打 `no_combo`，`battle_scene._hit_visual` 看到就不交给连击器。
- 专项 `xiyou_t771_weapon_rework` 137/137（新增 21 条：`r2h_*` 混子嘲讽与不服、`r2s_*` 实扣与盾、`r2f_*` 四骑士本体＋生存战八个真实战斗探针；七首之龙沿用 `r1s_*`）。改坏验证：去掉嘲讽过滤 → `r2h_pool_main_knight_empty`、`r2h_taunt_adds_untouched` 红；去掉派生标记 → `r2h_defiance_kept` 红；溅射行改回应打值 → `r2s_one_hp_row`、`r2s_one_hp_popup` 红；去掉 `no_combo` → `r2s_shield_row` 红。
- 没做：连击器不跳过 0 伤害行只改了战斗画面一处，没有画面实测；没跑云端和大选测。
