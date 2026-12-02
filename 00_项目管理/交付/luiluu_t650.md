# 交付：luiluu/t650

- 车道／工作者：T650 芙空咩咩子 K4 咩咩子 1～49 级＋棘王（cc 车道，Opus＋medium；接续撞额度停掉的前一会话）
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【cc·T650·未经审查】天启篇咩咩子：1～49 级棘刺＋50 级棘王战斗机制（dev.待定）

- 依据：私密仓《重制设定/天启篇_新角色_芙空与咩咩子_设定_v2.3.md》4.1、4.2（含 1.4 通用词、5.3 挂点 1／3／7／8／10）；K1（T647，dev.992）骨架之上。
- 新文件 `modes/xiyou/core/tianqi_miemiezi.gd`（`XTianqiMiemiezi`）放咩咩子全部战斗逻辑；`tianqi_fukong.gd` 只在各分发处加一行转发（与 K2 红光路、K3 异化路的约定）。
- 1～49 级：棘刺 0～5（状态栏 `白刺·一～四` → `黑刺`），飞刺重砸命中 +2（命中 1＋额外 1）并溅射另 2 个敌人，冲撞命中 +1，受击 +1（每回合 1 次）；白刺每层暴击率 +5%、暴伤 +10%，黑刺 +50%／+100% 并无视 25% 防御；黑刺单次受伤超最大生命 30% 碎 1 层进软化；奥义需黑刺，打全体＋飞射 5 根黑刺，放完清空进软化；软化（防御 −20%、速度 +30%）长回黑刺或 2 回合结束；绝境再生软化中长刺翻倍；噬龙威压开战 2 层、打有护盾／增益的敌人再无视 15%；噬龙狂热低血增伤、击杀／破盾回 TP 并追击飞刺重砸（每回合 1 次，追击不长刺）。
- 50 级棘王：金刚棘 0～5（`金刚棘·一～五`，0 层显示 `金刚棘`），开战满 5 层，敌人扣不了；连斩（5 段）剥 1 层、棘钉连射（6 段，55 级）剥 2 层，层数不够放不出；每回合开始 +1，棘王咆哮补满；0 层仍必附裂伤、无视 25% 防御。裂伤 0～5（敌方头上 `裂伤·一～五`，独立状态号，不和宿傩 2637 共用）：每次出手每个打到的目标 1 层，连斩主目标叠满、其余 +2；3 回合；敌方每次行动前先结算尖刺领域 +1，再按层流血（每层攻击力 80%，可暴击），流血致死这次不行动；冲撞先挂后爆 2 层，奥义·极爆全场、每层回 2% 最大生命封顶 30%、不扣金刚棘、冷却 5。剥落反击每回合 2 次附 1 层裂伤；嗜血狂战按全场裂伤（封顶 15 层）加暴伤与吸血；生态霸主按损血加攻速（封顶 +30%）、每场 1 次免死并反击金刚飞刺砸；棘王咆哮 2 回合免控、20% 吸血、敌方全体畏缩。
- 再动：噬龙咆哮／棘王咆哮、棘钉连射（目标半血以下）都走 K1 的 `queue_extra`，占每回合 1 次名额；追击、反击、流血、引爆走派生结算，不占名额。
- T647 核 P3④：棘王形态从对象 meta 改存存档分区 `flags.tianqi.miemiezi.king`（XTianqiSave 登记「miemiezi」分区，老档缺当 false）。棘王入口未接（Kyo 12-01「进阶条件和需求我们还没做」）：不自动进阶、不读档补，只保留 `XTianqiFukong.set_miemiezi_king` 接口。
- T647 核 P3③：混乱时自动咆哮的目标不被 XConfusion 改走（`battle_logic.targets_for` 问 `XTianqiMiemiezi.keeps_own_target`）。
- 数值按稿区间取中值暂填，全部标 `PROVISIONAL_T643`（待 T643 统一重排）；噬龙狂热回 TP 稿未给数，暂填 10。
- 开关：`XTianqiMiemiezi.ENABLED = false` 时咩咩子只剩 K1 骨架（棘刺、裂伤等全部不结算、状态与隐藏技能不出表）。
- 西游档零改动：所有入口都过 `XTianqi.active`，182 仍由 XTianqiPlaceholders 对西游档隐藏。
- 玩家可见：天启篇咩咩子的棘刺／金刚棘／裂伤状态栏与技能效果生效（状态说明文字待小A 审）。

## 交接板

- 下一步：棘王进阶入口（条件、界面）另单；T656 大招演出；裂伤图标暂借 706、白刺 615、黑刺／金刚棘 881，美术另单。
- 用户试玩说明：天启篇咩咩子战斗里棘刺、黑刺、软化、奥义生效；50 级棘王要用测试接口进，正式入口未接。
- 需要用户决定：无

## 进度账

- 天启篇新角色芙空咩咩子：K4 咩咩子战斗机制完成（数值待 T643 统一）。

## 可优化（流程／工具／效率）

- 建议：5.3 挂点 7「敌方行动前」统一入口——本单在 `battle_logic.act` 直接调 `XTianqiMiemiezi.before_action`（避免和 K2 同时改 `tianqi_fukong.gd` 公共骨架撞车）；K2 龙气焦土、K3 侵蚀接入时宜收成 `XTianqiFukong.before_action` 一处转发（归总装或 K3 车道）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic.act`（敌方行动前插一段） | 行动总入口（`git grep -n 'act(' -- '*.gd'` 很多） | 只在 `not skipped and not u.is_actor()` 时调；`before_action` 非天启篇档、场上没有咩咩子、敌人身上没裂伤且无尖刺领域时直接返回 []，不改 skill；流血致死时 skill 置 null，走现成「没有行动」分支 |
| `XBattleLogic.targets_for`（混乱分支加一问） | 39 处（`git grep -n -F 'targets_for(' -- '*.gd'`） | 只有 confusable＝true 且混乱时才多问一句；`keeps_own_target` 只对咩咩子的两个咆哮返回 true，其他全员照旧走 XConfusion |
| `XBattleLogic.setup`（开战移除状态之后加 `start_states`） | 开战一处 | 只给天启篇的咩咩子补挂棘刺／金刚棘状态栏 |
| `XActor.add_state`（加一道拦截） | 角色加状态总入口 | `blocks_state` 只在咩咩子身上有棘王咆哮状态（11529）时挡控制类（restriction≥1 与元素停手），其余恒 false |
| `XTianqiFukong.form_of`／`set_miemiezi_king` | 3／4 处（`git grep -n -F 'XTianqiFukong.form_of' -- '*.gd'`） | 咩咩子分支转发到 XTianqiMiemiezi，读写存档分区；芙空分支不动；K1 测试 62/62 |
| `XTianqiFukong` 其余分发（skill_specs、skill_rec、has_state、state_rec、formula、start/end_battle、on_death、start_turn、meets、param_rate、damage_ops、begin、after_apply、hp_damage、finish） | 各 1～3 处 | 每处一行转发，咩咩子以外 own() 判否直接返回，芙空逻辑不变（K1 62/62） |
| `XTianqiSave.SECTIONS`（加 miemiezi 分区） | 门面 | 只登记，无 fill；xiyou_tianqi_save 82/82、天启篇存档登记.py 通过 |
| `发行空壳特例.json` | 发行空壳 | 加 XTianqiFukong.param_rate＝1.0、state_rec／XTianqiMiemiezi.before_action 空值安全理由；check 通过 |

## 验证

- 专项 `tests/xiyou_tianqi_miemiezi_k4.tscn`：59/59（本机，`--audio-driver Dummy`）。
- 回归 `tests/xiyou_tianqi_fukong_k1.tscn` 62/62、`tests/xiyou_tianqi_save.tscn` 82/82（本机）。
- `发行空壳.py check` 0；`天启篇存档登记.py` 0。
- 云端选测：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46755093909 （提交 bc4568a07，选测 585 场景 16 片）：1 个失败 `xiyou_tianqi_swap_view.tscn`，偶发 2 个（brand、gongfa_shop，单跑通过算过）。swap_view 是既有问题：在基准 4e371fb95（main，无本分支改动）的临时工作树里本机单跑同样失败（57/62，`sequence_player.gd:386` 起 `set_mirror` on Nil），本分支本机 56/62，失败项同一类（scene_waiting_input／scene_*_line），与咩咩子无关；没修，建议另派。
- 云端 ⚠：`云端选测.py run` 提示上次 `--补齐` 时总装正在合并、参照没刷新。
- 截图：无（本单无界面改动；状态栏名称在专项里核）。

## R1：小A Neon 核查逐条回应（P1 0／P2×6／P3×3＋文字）

| 编号 | 处理 | 回归断言（xiyou_tianqi_miemiezi_k4） |
| --- | --- | --- |
| P2-1 流血、引爆可能未命中 | 已改：SK_BLEED 11561、SK_DETONATE 11562 hitType 改 0（必中），伤害类型仍物理 | `r1_p2_1_bleed_certain_hit` |
| P2-2 引爆先移层后结算 | 已改：`_detonate` 先 `_derived_hit` 结算，再移层（目标被打死时 on_death 已清，判 `_lacer.has`）；嗜血狂战暴伤与吸血按引爆前层数 | `r1_p2_2_detonate_settle_then_remove`（全场只这 5 层，引爆后有吸血回复） |
| P2-3 噬龙威压不认增益状态 | 已改：`_has_buff` 补查敌方状态，BossStatus 归 Buff 且有图标（同 xinmo_traits.steal_safe_state） | `r1_p2_3_pressure_buff_state` |
| P2-4 主目标闪避时溅射落回主目标、溅射命中反触发 +2 | 已改：主招第一个目标在 after_apply 记为 `_cast.main`（未命中也记），溅射池排除它；长刺、冲撞破甲眩晕与引爆、棘钉再动都只认「主目标本身被这一招打中」 | `r1_p2_4_evaded_main_no_splash_no_spike` |
| P2-5 非标准行动不 flush | 已改：`battle_logic.act` 收尾在 `XTianqiFukong.flush_counters` 后加一行 `XTianqiMiemiezi.flush`（不动 fukong.flush_counters，避免和 T648 撞；T648 那边去提前返回的改动照合） | `r1_p2_5_apex_flush_nonstandard`（敌人无行动 started＝false，霸主免死后解控＋反击照出） |
| P2-6 cracked_now 残留、多段第 2 段顶掉软化 | 已改：去掉 cracked_now 标记，碎层时直接记 `hit_turn＝本回合`（占掉本回合受击长刺），多段后几段、致死保命后都不会再长回黑刺；下回合受击照常长 | `r1_p2_6_crack_multi_hit_keeps_soft`、`r1_p2_6_next_turn_regrow` |
| P3 tianqi_save.gd 误粘注释 | 已改：jinran 注释还回 jinran 那行，miemiezi 行只留自己的 | 存档登记 0、xiyou_tianqi_save 82/82 |
| P3 _bleeding 只写不读 | 已删 | `r1_p3_no_bleeding_var` |
| P3 第三条 | 派单没列具体内容，没改 | — |
| 文字 4 处 | 照派单原文改：裂伤说明、金刚棘 0 层单写、狂热追击「顺势追击」、生态霸主「触发生态霸主」 | `r1_text_lacer`、`r1_text_diamond0`、`r1_text_frenzy`、`r1_p2_5_apex_flush_nonstandard`（比全文） |

- R1 验证：专项 `xiyou_tianqi_miemiezi_k4` 70/70，`xiyou_tianqi_fukong_k1` 62/62，`xiyou_tianqi_save` 82/82（本机 `--audio-driver Dummy`）；发行空壳 check 0；天启篇存档登记 0。
- R1 云端选测：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46763541398 （提交 6658f8781，585 场景 16 片）：唯一失败仍是 `xiyou_tianqi_swap_view.tscn`，与 R0 同一个既有问题（基准 main 上本机也失败，见上方「验证」），无新增失败。
- 发行空壳：`XTianqiMiemiezi.flush` 被西游代码调用，登记进「已确认空值安全」。
- 棘王仍不自动进阶。

## 已知边界

- 同一行动结果里移除过的状态当次加不回（原版 isStateRemoved）：裂伤／金刚棘层数在一次行动里先升后降回到本行动已移除过的层时，状态栏图标可能当次缺一格，层数本身（模块内计数）不受影响，下一次行动刷新。纸面上冲撞「挂 1 爆 2」、奥义爆全场都不会撞上，没专门处理。
- 本会话误用过一次 `pkill -f` 按场景名停自己卡住的测试进程（只命中本车道自己起的那个 Godot），以后不用。

## 本分支提交

- c880020a9 WIP: T650 咩咩子模块初稿（接续前会话）
- 92a445b0e T650 咩咩子 1～49 棘刺＋棘王：挂点接线、多段、开战状态栏、专项测试
- fcf20ce4e T650 发行空壳特例登记
- bc4568a07 T650 棘王存档字段改登记分区，测试加存读档往返
- bb4c916a5 T650 交付单
- 643914c9b T650 补 .gd.uid（云端选测跑在 bc4568a07，之后只加交付单和 .uid）
- 6658f8781 T650 R1：修小A Neon 核查 P2×6、P3×2、文字 4 处，补回归断言
- （本条交付单更新）
