# 交付：luiluu/t791

- 车道／工作者：T791 启封道法连击＋映元（cc，Sonnet 5.5＋medium，D351 选甲）
- 状态：可合并

## 变更记录草稿

## 2026-12-11 【cc·未经审查】T791 启封道法连击独立判定＋映元每次行动最多回 1 次（dev.待定）

- 改了什么（按方案稿「实现单」选甲，D351）：①`lianji_followup` 去掉 `take_extra`，连击不再占「每回合最多多动 1 次」，再动、再释放照常拿预算；②`brand.json` 给 `lianji` 加 `from_slot: 3`，悟道候选 `daofa_roll` 里境 1 那格永远掷不出连击，境 3、境 5 两格照常随机、不保底；已学的照样生效；③映元回蓝加「这次行动对同一人最多 1 次」登记表（`XTianqiBrand.yingyuan_take`，`act_begin` 清表），再动算新行动。西游档零改动。
- 没做：启封没有老档（D339），老档兼容、钉住候选替换不做；基准队消融脚本连击本来在境 3，不用挪；D271 五档要量的数并进 T687，本单不量。
- 开关（默认开，关掉回 T681 原样）：`XTianqiBrandRealm.LIANJI_INDEPENDENT_T791`（连击独立＋from_slot）、`XTianqiBrandRealm.YINGYUAN_ONCE_T791`（映元每次行动 1 次）。登记 O-735。
- 说明文字（占位，没过小A 打磨）：连击 `desc`／`lianji` 技能说明删「计入每回合最多多动 1 次」，映元 `link` 加「（每次行动最多 1 次）」。
- 玩家可见：启封档道法「连击」说明不再写占多动次数、境 1 悟道格不再出连击；映元回蓝变少（群攻多段不再逐段回）。
- 测试：`xiyou_tianqi_t681_3c`（84/84）新增并反向验证（关开关后 4 项变红）：连击后预算仍在、预算用光后仍能连击、单次行动 1 下、开关关掉用光后出不了；境 1 格 150 次永远不出、境 3／5 有出有不出、开关关则境 1 能出；已学境 1 连击照样生效；映元同一次行动 3 敌 5 段只回一次、再动再回、开关关逐段回。
- 选测直接相关 18 个（tianqi_brand_realm／brand／zhenqi_daofa／zhenqi／determinism／balance／text_batch23／ledger／ledger_p3／qiling／elements／element_effects／followup_kill／rewards／qiyin_seq_kill／save／gojo_trials）全过。`xiyou_json_cache` 4 项失败（tricky.cache_written 等）在改动前的 6eabdfd4a 上同样 102/106，与本单无关。没跑云端、没跑全量（任务要求）。
- **R1 返修（小o 退回 P2）**：映元登记表原先只在 `act_begin` 清，回合末独立结算（领域到期自动放「神灶：开」这类，不经 `act`）会沿用上一行动的记录被拦。现加 `XTianqiBrand.yy_clear`，在 `start_turn`、`end_turn` 开头、`XTianqiBrand.end`（战斗结束；开战时元数据重建）都清。新专项 `link.yingyuan_end_turn_clears`、`link.yingyuan_start_turn_clears`，去掉修复后两项变红（84/86）；敌方行动内同一人多次反击只回一次的原断言仍过。`xiyou_tianqi_t681_3c` 86/86、`xiyou_determinism` 372/372，没跑云端。报告里的 P3 未改。
- 没量／没核：「几率钉 100% 时一回合最多 2 次行动、2 下连击且战斗正常结束」用单次行动 1 下＋`_lianji_depth` 防重入覆盖，没单独跑整场钉 100%；`battle_logic.gd` 只改了一行注释；选测 battle_logic 441 个场景没跑。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-735 | `modes/xiyou/core/tianqi_brand_realm.gd` `XTianqiBrandRealm.LIANJI_INDEPENDENT_T791`、`YINGYUAN_ONCE_T791`；`core/tianqi_brand.gd` `yingyuan_take`；`core/tianqi_elements.gd` `after_apply`；`tianqi_data/brand.json` `lianji.from_slot` | 启封道法「连击」占每回合多动预算、第一格悟道就可能掷到，映元群攻多段逐段逐目标回蓝（一招最多回 45%） | 仅启封：连击独立判定不占多动预算，境 1 悟道格不出连击（`from_slot: 3`）；映元每次行动对同一人最多回 1 次；西游档不变 | Kyo 2026-12-11（D351 选甲） | 两个开关置 `false` 回 T681 原样 | cc | 保留 |

## 调用方逐处结论

- `lianji_followup`（8 处同名）：唯一真调用 `battle_logic.gd` `_act_body`，签名未变，只是内部不再 `take_extra`；开关关则原样。
- `daofa_roll`（8 处）：签名不变；只在候选池里按 `from_slot` 过滤，`left` 空与「已钉住且全在 left」判定照旧；`xiyou_zhenqi_daofa`、`xiyou_tianqi_brand_realm` 等调用方专项全过。
- `after_apply`（99 处同名）：签名不变，仅映元一段多了登记表判断；无战斗现场时（`fight` 为空）不限，等于旧行为。
- `act_begin`（57 处）：`XTianqiBrand.act_begin` 只多清一张 `yy_seen`，两处调用方（`act`、`_forced_run`）不变。
- `hufa_guard_for`、`_daofa_rand`、`daofa_skill_view`、`_act_body`：只因同文件行号变动被粗数命中，函数体未改（`_act_body` 仅一行注释）。

## 交接板

- 下一步：合并后 O-735换实际编号；T687 量数（连击每场次数、普攻占比、映元回蓝）；说明文字过小A。
- 用户试玩说明：启封档新悟道，境 1 格不出连击；连击不再和再动抢次数。
- 需要用户决定：无

## 进度账

- 无

## 可优化（流程／工具／效率）

- 无
