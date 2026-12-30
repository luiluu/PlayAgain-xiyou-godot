# 交付：luiluu/t1000

- 车道／工作者：T1000 西游档冻结／小A（gemini-4-neon high）
- 状态：可合并

## 变更记录草稿

### 2026-12-30 【小A·T1000·未经审查】T1000 西游档冻结：推送留底分支，西游专用测试移出默认整套与门槛改手动（dev.待定）

- 依据 D572（Kyo 12-30：西游档不再更新）、`xiyou-design-docs/协作交接/核查报告/T970_西游档独有清单.md`，以及协调 `msg_9020231e9a40` 与接续复审口径执行。
- **1. 西游留底分支（已核查安全并推送远端 `github`，仅留底不合回主线）**：
  - `xiyou-final` → `43966fb13a22ce16aa141156a5f39667ddabd9ff`（线上 0.06.02 / `dev.904`，原 `github/patch/v0.04`，核对 `build_info.json` 与 `核查报告/圣诞装备八维追查.md`）。
  - `xiyou-final-0603` → `fa52e477323f88d3bcdc6e9a2d7f09f5cc63af14`（按协调选 B，在临时 `--shared` 副本中以 `rel-0603-gates` `592d19aaa` 为底无冲突 cherry-pick T851 `80a6bce0d` 标题设置页屏蔽掉落闪退修复；提交说明写明「留底，没发过、没走发版流程」；实跑 Godot `--import` 退出 0 且 0 SCRIPT ERROR、`res://tests/xiyou_title_options.tscn` 过 `118/118`；`rel-0603-patch` / `rel-0603-main` / `rel-0603-gates` 原样未动，临时副本已删）。
  - 安全检查：两分支均无 `.pem`/`.key`/`save_seal_key`/`pck_encryption_key`/财务源码/兑换码明文（`redeem_codes.json` 仅哈希、`honghuang_redeem.json` 为空数组，`BEGIN PRIVATE KEY` 仅在单测 mock），`TA07`（`5c33fa421`）均不在祖先链中；未碰发版密钥目录与玩家频道。
- **2. 西游专用测试移出默认整套（保留手动入口）**：
  - 新增清单 `03_再刷重制_Godot/07_开发环境/西游专用测试.json`：全库 1,078 场中移出 **153 场**（原版批量对照 69 场 + 西游独有玩法 83 场 + 西游逐字节锁 1 场），默认整套保留 **925 场**（全部启封场 + 全部共用底子 + 47 场复审回收 + 30 场拿不准暂留）。
  - 接入 `并行测试.py`（默认跳过清单，手动 `--include-xiyou` / `--xiyou-only` / `XIYOU_INCLUDE_LEGACY_TESTS=1`，点名跑单场不受影响）、`云端选测.py` 与 `.github/workflows/godot-tests.yml`（默认 `full` 跑 925 场，手动 `xiyou_only` 对应 `ci-xiyou/`、`all` 对应 `ci-all/`）、`选测.py`（`--affected` 默认跳过清单，直接改该测试文件或设 `XIYOU_INCLUDE_LEGACY_TESTS=1` 时保留）。
- **3. 西游零差与发行空壳门槛改手动（脚本与排除表原样留给 T971）**：
  - `检查.sh`：新增 `--xiyou-gates`（`CHECK_XIYOU_GATES=1`）、`--include-xiyou`、`--xiyou-only`；`发行空壳.py check` 移至 `--xiyou-gates`；`探针登记检查.py`、`补跑事件状态探针.py`、`共性参照验收.py`、`事件空绿扫描.py --check` 移至 `--oracle`；启封自身存档检查（`天启篇存档登记.py`、`随机守卫.py`、`切档缓存登记.py`）、`测试导出过滤.py`、`测试发行预设排除检查.py`、`内容覆盖检查.py`、`天启篇数据校验.py` 全部保持默认必跑。
  - `交付门禁.py`：`shell_check`（`发行空壳.py check`）改为设 `XIYOU_RELEASE_STUB_GATE=1` 时运行；`交付自检.py` 与 `00_项目管理/交付/README.md` 同步去除默认强制提示。
  - `测试发行空壳.py`：4 条真实工程断言改为 `CHECK_XIYOU_GATES=1` 手动跑，全部合成夹具单测照常默认跑；`发行空壳.py`、`发行空壳特例.json`、`export_presets.cfg` 排除表原样保留。
- **4. 未删任何西游代码和素材**：`git diff -- 03_再刷重制_Godot/01_Godot工程/` 为空。

## 云端整套全绿与前后对比

- 云端默认整套（`ci-full/luiluu/t1000`，提交 `85a6878fc9`）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/52734049736 （**925/925 全绿，0 failed，0 flaky**；`ci-full/luiluu/t1000` 分支与本轮运行附件均已清理）。

| 对比项 | 改前基线 1（1229b 全绿，run `52628535972`） | 改前基线 2（1230a，run `52705246185`） | 改后默认整套（T1000，run `52734049736`） | 变化 |
| --- | --- | --- | --- | --- |
| 默认整套场数 | 1,074 场 | 1,078 场 | **925 场**（925/925 全绿） | **-153 场（-14.2%）** |
| 分片数 | 16 片 | 16 片 | 11 片 | -5 片 |
| 总作业计费时长（job-min） | 380.3 min | 367.6 min | **297.1 min** | **-70.5 ~ -83.2 min（-19.2% ~ -21.9%）** |
| 累计场景耗时（testSeconds） | 42,440s（707.3 min） | 39,912s（665.2 min） | **33,344s（555.7 min）** | **-6,568s ~ -9,096s（-16.5% ~ -21.4%）** |
| 最长单分片耗时 | 34.6 min（2,078s） | 28.9 min（1,736s） | 31.7 min（1,903s） | 因分片自动缩至 11 片未铺满 16 片 |
| 总墙钟耗时 | 38.3 min（2,297s） | 34.6 min（2,076s） | 36.1 min（2,167s） | 见下方「可优化」 |

## 三处共用代码破坏验证（保留默认测试全抓到）

| 编号 | 破坏的共用代码 | 破坏方式 | 保留的默认测试（确认不在西游清单） | 基线 | 破坏后 | 还原后 |
| --- | --- | --- | --- | --- | --- | --- |
| M1 伤害公式 | `modes/xiyou/core/damage.gd` (`eval_formula`) | 函数入口返回 `0.0` | `xiyou_tianqi_attack1.tscn` | `rc=0` 15/15 | `rc=1` 13/15（`FAIL actor_preview_x1 [0.0,2083.0]`、`FAIL enemy_preview_x4`） | `rc=0` 15/15 |
| M2 地图事件 | `modes/xiyou/core/mv_event_core.gd` (`_condition`) | 111 类型 4 恒返回 `false` | `xiyou_cond111.tscn` | `rc=0` 8/8 | `rc=1` 6/8（`FAIL map`、`FAIL battle`） | `rc=0` 8/8 |
| M3 存读 | `modes/xiyou/core/xsave.gd` (`valid_data`) | 字典恒返回 `true`（放行坏档） | `xiyou_save_corrupt.tscn` | `rc=0` 53/53 | `rc=242`（`FAIL rejects_orbState_array` 并触发坏档解析异常） | `rc=0` 53/53 |

三处验证结束后已全部还原，`git diff -- 03_再刷重制_Godot/01_Godot工程/` 为空。

## 工具单测与回归

- `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：29/29 全部通过（217 秒，退出码 0，含 `CheckerTests`、`CheckerStubParseTests`、`测试交付自检.py`、`测试发行空壳.py`）。
- `测试选测.py` 其余 18 个测试类（含新增 `LegacyXiyouManifestTests`）：121/121 全部通过。
- `CHECK_XIYOU_GATES=1 python3 03_再刷重制_Godot/07_开发环境/测试发行空壳.py`：34/34 全部通过（验证手动开启时旧空壳门禁仍正常）。

## 接续复审 6 项核对与「启封由某场覆盖」抽查明细

1. **`xiyou_t786_redeem_code.tscn`**：已放回默认整套（方桌执事卡勒斯有「输入兑换码」、里德走兑换码）；洪荒其余 6 场继续移出。
2. **`xiyou_rules_d*`（64 场）**：实查 `slice_d1.json`～`slice_d6.json`，六难度均覆盖相同的 162 角色、632 敌群、968 独立技能、252,529 条伤害行；d2 与 d3 并列具最多 `passives=3`（`[6168, 5980, 5548]`）与 `startStates=3`（`[995, 1691, 1631]`），且 `XTianqi.NUMERIC_LEGACY = 3`（普通难度）正是启封五档开局基准难度、d3 已拆 16 份均衡可并行（单场 38～62s）→ **保留难度 3 整组 16 场（`xiyou_rules_d3.tscn`～`_d3p.tscn`）**，移出其余 48 场（d1/d2/d4/d5/d6）。
3. **`event_compare` 4 场 + `cover_interp` 1 场 + `troop_events` 7 场**：实查 run `52705246185` 真实耗时，4 场 `event_compare` 按序号取余均分全 30,658 例（含 1～36 层地图与公共事件，各 362～394s）、7 场 `troop_events` 覆盖 1,051 条敌群事件 + 381 条 `skillCE` + 随机敌群严格分支（总计 1,304s）→ **12 场全部放回默认整套**，零漏测启封 1～36 层地图与敌群事件。
4. **`zhenqi` / `zhenqi_break` / `zhenqi_daofa` / `zhenqi_standin`**：核查 `xiyou_tianqi_t681_3c.gd` 与 `xiyou_tianqi_brand*.gd` 只测启封新增烙印/七境/9 道法，未逐条顶上 `XZhenqi` 底层表与钩子（而 12 个 `tianqi_*.gd` 直接依赖 `XZhenqi`），且 4 场共仅 67.8s → **4 场全部放回默认整套**。
5. **6 场逐一查代码路径**：
   - 放回 4 场：`xiyou_super_acquire.tscn`（启封走 `XItemMarks.can_acquire_item`/`recruit_actor_id`）、`xiyou_super_deploy.tscn`（启封共用 `XItemMarks.can_deploy`/`enforce_party`/整队页）、`xiyou_floor_inherit.tscn`（`core/tianqi_sect.gd:759` 在启封默认开放 15/20/25 层传承人）、`xiyou_difficulty_troop.tscn`（`tianqi_combat.gd:57` 直接调用 `XEnemy.difficulty_rates` 且 `battle_logic.gd` 共用 `XEnemy.setup`）。
   - 确认移出 2 场：`xiyou_hangup_heartsteel.tscn`（`core/hang_up.gd:67` 硬门控 `not XTianqi.active`，启封设置页由 `xiyou_hangup_options` 覆盖）、`xiyou_fabao_99_scale.tscn`（`core/magic_weapon.gd:106` 硬门控 `not XTianqi.active`，启封共用的 `LEVEL_99`/`FLOOR_CAP`/`level_cap` 由 `xiyou_fabao_rework`/`xiyou_magic_weapon_level`/`xiyou_tianqi_phase4`/`xiyou_tianqi_summit` 覆盖）。
6. **「启封由某场覆盖」逐条打开核对（实核 25 场，发现 10 场对不上已全部放回）**：
   - **核出对不上 → 放回 10 场**：`xiyou_dual_exclusive.tscn`（`core/tianqi_jinran_forge.gd:61` 仍在调 `XEquipment.dual_blocked`，`xiyou_t771_weapon_rework` 未测）、`xiyou_character_gear_help.tscn`（`ui/help_card.gd:201,315` 与 `core/toji.gd:267` 启封仍在调 `XCharacterHelp`/`XGarou.relic_help_lines`）、`xiyou_power_hidden.tscn`（全页「战力」隐藏扫描启封共用）、`xiyou_designation_plate.tscn`（`XDesignationPlate` 地图/存档/选线共用）、`xiyou_window_rects.tscn`（九页 `XMVWindow` 布局回归）、`xiyou_smart_ai_profile.tscn`（`battle/smart_ai_profiles.gd:67,88,160` 仍在启封运行）、`xiyou_difficulty_enemy.tscn`（`XEnemy.difficulty_rates`）、`xiyou_enemy_warehouse.tscn`（`XEnemy.warehouse_rate`）、`xiyou_hit_warehouse.tscn`（命中/闪避/暴击底子）、`xiyou_difficulty_notice.tscn`（`core/difficulty_notice.gd:79` 启封显示五档名）。
   - **实核确认真覆盖 / 真硬门控（15+ 场）**：`xiyou_t745_crown` → `xiyou_t901_tianqi_crown`；`xiyou_t683_abyss_drop_lock` → `xiyou_tianqi_t685_abyss_drop_lock`；`xiyou_xufeng_rework`/`t585`/`t586`/`release` → `xiyou_tianqi_xufeng`；`xiyou_pet_capture`/`synth`/`pets` → `xiyou_tianqi_pet_hide`；`xiyou_bulk_pills`/`percent_pills` → `xiyou_tianqi_ledger_p3`；`xiyou_t731_hubris_shadow` → `xiyou_t678_growth_artifacts:429-436`；`xiyou_caocao_tianhu_states`（`core/state_effects.gd:956` 硬门控）；`xiyou_t714_amulets`（`core/state_effects.gd:961,965` 硬门控）；`xiyou_yunxiao_heal`（`battle/smart_ai.gd:307,396,419` 硬门控）；`xiyou_smart_ai*` 16 场 → `xiyou_tianqi_smart_ai*`/`xiyou_t990_smart_ai_est`/`xiyou_smart_ai_revive`/`xiyou_smart_ai_profile`。

## 逐场列表

### 一、移出默认整套的西游专用测试（共 153 场，手动入口 `--xiyou-only` / `--include-xiyou` / `ci-xiyou/`）

#### 原版批量对照（69 场）

| 场景 | 移出理由 |
| --- | --- |
| `xiyou_actor1_damage.tscn` | 原版 1 号孙悟空普攻打敌群 3 误差 0.9% 逐条对照冻结 v0.28 |
| `xiyou_actor_p0.tscn` | 原版 11～131 号普通角色召唤公共事件与西游基础战斗基线对照 |
| `xiyou_battle_pixel.tscn` | 原版 RPGMV 旧战斗窗口逐像素位图对照（启封走新界面皮肤 xiyou_ui_skin*） |
| `xiyou_rules.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d1b.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d1c.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d1d.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d1e.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d1f.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d1g.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d1h.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d2.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d2b.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d2c.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d2d.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d2e.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d2f.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d2g.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d2h.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d4.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d4b.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d4c.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d4d.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d4e.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d4f.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d4g.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d4h.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d5.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d5b.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d5c.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d5d.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d5e.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d5f.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d5g.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d5h.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6b.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6c.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6d.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6e.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6f.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6g.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6h.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6i.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6j.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6k.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6l.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6m.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6n.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6o.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_rules_d6p.tscn` | 西游其余五难度（d1/d2/d4/d5/d6）原版 MV 参照重复对拍（共用伤害公式已留难度3普通整组16场 xiyou_rules_d3* 覆盖全部162角色/632敌群/968技能/252529行及3被动+3开战状态） |
| `xiyou_smart_ai.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_b.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_c.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_d.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_e.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_f.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_g.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_h.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_i.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_j.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_k.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_l.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_m.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_n.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_o.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_smart_ai_p.tscn` | 西游原版智能 AI（1/8/9/10 切片）16 场批量对拍 smart_ai.json（启封走 o_tianqi_smart_ai/预览底座由 xiyou_tianqi_smart_ai*/xiyou_t990_smart_ai_est/xiyou_smart_ai_revive/xiyou_smart_ai_profile 覆盖） |
| `xiyou_system_evidence.tscn` | 原版 RPGMV 旧系统页（含宠物/法宝）成对截图与窗口矩形对照（启封走新界面皮肤 xiyou_ui_skin*） |
| `xiyou_ui_pixel.tscn` | 原版 RPGMV 旧菜单/商店等窗口逐像素位图对照（启封走新界面皮肤 xiyou_ui_skin*） |

#### 西游独有玩法（83 场）

| 场景 | 移出理由 |
| --- | --- |
| `xiyou_affix_rate.tscn` | 西游 v0.62 路线/洪荒诅咒词条概率浮动对照（core/affix_rate.gd:137 启封隐藏且走 XTianqiAffixRoll） |
| `xiyou_baby_all_actors.tscn` | T970 1.5 节西游开局/宝宝/教派/轮回分支及启封不可达地图（Map055/221/224 与 2302/2303/2307 教派页） |
| `xiyou_bulk_pills.tscn` | 西游淬元丹与批量吃丹（启封丹药已下架，由 xiyou_tianqi_ledger_p3 覆盖） |
| `xiyou_caocao_tianhu_states.tscn` | T491 纯西游曹操106/天虎1341状态移植（core/state_effects.gd:956 _caocao_tianhu_active 硬门控 not XTianqi.active） |
| `xiyou_challenge_passives.tscn` | 西游困难/地狱/天灾挑战被动 2872～2897 层门对照（启封由 XTianqiNoDiffPassive 剥除难度被动） |
| `xiyou_difficulty_actor.tscn` | 西游灭世/洪荒/混沌 7～9 难度角色侧原版事件对照（启封不走 7～9 难度事件） |
| `xiyou_difficulty_inherit.tscn` | 西游入队难度被动继承对拍（启封由 XTianqiNoDiffPassive.filter_profile_skills 剥除三个难度被动） |
| `xiyou_difficulty_inherit_battle.tscn` | 西游开战难度被动继承对拍（启封由 XTianqiNoDiffPassive 剥除难度被动） |
| `xiyou_difficulty_inherit_load.tscn` | 西游读档难度被动继承对拍（启封由 XTianqiNoDiffPassive.sync_after_load 剥除难度被动） |
| `xiyou_difficulty_source.tscn` | 西游难度继承找替代角色顺序（启封由 XTianqiNoDiffPassive 剥除难度被动） |
| `xiyou_elemental_king.tscn` | T970 1.1 节纯西游元素之王的赐福模块（elemental_king.gd 硬门控 not XTianqi.active） |
| `xiyou_empress_draw.tscn` | T970 1.1 节纯西游洪荒难度、洪荒碑、洪荒称号与女帝抽取（启封无洪荒难度；通用兑换码 xiyou_t786_redeem_code 已留回默认整套） |
| `xiyou_fabao_99_scale.tscn` | 纯西游法宝 99→888 折算与 >99 老档迁移（core/magic_weapon.gd:106 scale_active 硬门控 not XTianqi.active；启封共用的 LEVEL_99/FLOOR_CAP/level_cap 由保留场 xiyou_fabao_rework/xiyou_magic_weapon_level/xiyou_tianqi_phase4/xiyou_tianqi_summit 覆盖） |
| `xiyou_fabao_card_t588.tscn` | T588/T595 纯西游法宝说明卡文字改造（仅西游档生效，天启篇卡面零改动） |
| `xiyou_fest_lobby.tscn` | T970 1.1 节附列已过期冠军庆典活动（2026-12-03 已结束且启封无旧档） |
| `xiyou_fest_reward.tscn` | T970 1.1 节附列已过期冠军庆典活动（2026-12-03 已结束且启封无旧档） |
| `xiyou_fest_road.tscn` | T970 1.1 节附列已过期冠军庆典活动（2026-12-03 已结束且启封无旧档） |
| `xiyou_floor30_seeker.tscn` | T970 1.5 节西游开局/宝宝/教派/轮回分支及启封不可达地图（Map055/221/224 与 2302/2303/2307 教派页） |
| `xiyou_floor_reach224.tscn` | T970 1.5 节西游开局/宝宝/教派/轮回分支及启封不可达地图（Map055/221/224 与 2302/2303/2307 教派页） |
| `xiyou_hangup_heartsteel.tscn` | 纯西游挂机叠钢模式（core/hang_up.gd:67 heartsteel_mode_available 硬门控 not XTianqi.active，启封不可达；启封设置页可见性由保留场 xiyou_hangup_options 覆盖） |
| `xiyou_honghuang_curse.tscn` | T970 1.1 节纯西游洪荒难度、洪荒碑、洪荒称号与女帝抽取（启封无洪荒难度；通用兑换码 xiyou_t786_redeem_code 已留回默认整套） |
| `xiyou_honghuang_curse_battle.tscn` | T970 1.1 节纯西游洪荒难度、洪荒碑、洪荒称号与女帝抽取（启封无洪荒难度；通用兑换码 xiyou_t786_redeem_code 已留回默认整套） |
| `xiyou_honghuang_monument.tscn` | T970 1.1 节纯西游洪荒难度、洪荒碑、洪荒称号与女帝抽取（启封无洪荒难度；通用兑换码 xiyou_t786_redeem_code 已留回默认整套） |
| `xiyou_honghuang_reward.tscn` | T970 1.1 节纯西游洪荒难度、洪荒碑、洪荒称号与女帝抽取（启封无洪荒难度；通用兑换码 xiyou_t786_redeem_code 已留回默认整套） |
| `xiyou_honghuang_titles.tscn` | T970 1.1 节纯西游洪荒难度、洪荒碑、洪荒称号与女帝抽取（启封无洪荒难度；通用兑换码 xiyou_t786_redeem_code 已留回默认整套） |
| `xiyou_lobby_corruption.tscn` | T970 1.1 节纯西游大厅 2～4 阶异化腐化（lobby_corruption*.gd 硬门控 not XTianqi.active） |
| `xiyou_lobby_stage3_adjacent.tscn` | T970 1.1 节纯西游大厅 2～4 阶异化腐化（lobby_corruption*.gd 硬门控 not XTianqi.active） |
| `xiyou_lobby_stage4_transform.tscn` | T970 1.1 节纯西游大厅 2～4 阶异化腐化（lobby_corruption*.gd 硬门控 not XTianqi.active） |
| `xiyou_opening_branches.tscn` | T970 1.5 节西游开局/宝宝/教派/轮回分支及启封不可达地图（Map055/221/224 与 2302/2303/2307 教派页） |
| `xiyou_percent_pills.tscn` | 西游淬元丹与批量吃丹（启封丹药已下架，由 xiyou_tianqi_ledger_p3 覆盖） |
| `xiyou_pet_capture.tscn` | 西游宠物捕捉/喂养/合成/菜单（启封由 XTianqiPetHide 隐藏宠物系统，隔离由 xiyou_tianqi_pet_hide 覆盖） |
| `xiyou_pet_synth.tscn` | 西游宠物捕捉/喂养/合成/菜单（启封由 XTianqiPetHide 隐藏宠物系统，隔离由 xiyou_tianqi_pet_hide 覆盖） |
| `xiyou_pets.tscn` | 西游宠物捕捉/喂养/合成/菜单（启封由 XTianqiPetHide 隐藏宠物系统，隔离由 xiyou_tianqi_pet_hide 覆盖） |
| `xiyou_power.tscn` | 西游旧战力评分公式与原版 power.json 逐例对照（启封已隐藏战力显示；隐藏扫描 xiyou_power_hidden 与 clone_battler 预览 xiyou_status_power_panel 均留在默认整套） |
| `xiyou_reincarnation_entry.tscn` | T970 1.5 节西游开局/宝宝/教派/轮回分支及启封不可达地图（Map055/221/224 与 2302/2303/2307 教派页） |
| `xiyou_rift2_canglong.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_rift3_anim.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_rift3_anim_fx.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_rift3_anim_player.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_rift3_xufeng.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_rift4_anim.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_rift4_anim_fx.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_rift4_anim_player.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_rift_alien.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_rift_alien_parts.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_rift_backfill.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_rimuru_perf.tscn` | T970 1.1 节纯西游利姆露重做模块（rimuru.gd，启封 RIMURU_TIANQI=false） |
| `xiyou_rimuru_rework.tscn` | T970 1.1 节纯西游利姆露重做模块（rimuru.gd，启封 RIMURU_TIANQI=false） |
| `xiyou_status_power.tscn` | 西游旧状态页战力条与换装战力提示框逐像素对照（启封已隐藏战力显示；隐藏扫描 xiyou_power_hidden 留在默认整套） |
| `xiyou_t463_t465.tscn` | T463/T465 纯西游真气×天道加成与琴里/非天削弱（仅西游档生效，天启篇零改动） |
| `xiyou_t563_hunyuan.tscn` | T563 纯西游马宝国混元大成反伤调整（仅西游档生效，天启篇同名被动零改动） |
| `xiyou_t624_kotori.tscn` | T624 纯西游五河琴里火力与专武调平（仅西游档生效，天启篇零改动） |
| `xiyou_t683_abyss_drop_lock.tscn` | T683 纯西游深渊附加掉落 drop_lock（启封深渊 2903/3062 drop_lock 已实核由 xiyou_tianqi_t685_abyss_drop_lock 完整覆盖） |
| `xiyou_t702_qilinxing.tscn` | T970 1.1 节纯西游天海麒麟星重做模块（qilinxing.gd 硬门控 not XTianqi.active） |
| `xiyou_t711_qilin_anchor.tscn` | T970 1.1 节纯西游天海麒麟星重做模块（qilinxing.gd 硬门控 not XTianqi.active） |
| `xiyou_t714_amulets.tscn` | T714 纯西游智识护符1450/构史1446修复（core/state_effects.gd:961,965 硬门控 not XTianqi.active） |
| `xiyou_t731_hubris_shadow.tscn` | T731 纯西游狂妄影子保扬名开关 SHADOW_KEEP_XIYOU（启封 SHADOW_KEEP 已实核由 xiyou_t678_growth_artifacts:429-436 覆盖） |
| `xiyou_t745_crown.tscn` | T745 纯西游头顶外部账本与孤儿迁移（启封头顶不走外部账本，已实核由 xiyou_t901_tianqi_crown 完整覆盖） |
| `xiyou_t757_forge_books.tscn` | T970 1.1 节纯西游锻造书修复模块（xiyou_forge_books.gd 硬门控 not XTianqi.active） |
| `xiyou_t775_yomi_raven.tscn` | T775 纯西游黄泉免反击与渡鸦蓝耗封顶（仅西游档生效，天启篇零变化） |
| `xiyou_t781_alien_bar.tscn` | T970 1.1 节纯西游时空漩涡 2～4 阶、漫画过场与西游漩涡异化怪（rift*.gd 硬门控 not XTianqi.active） |
| `xiyou_t787_flee_spirit.tscn` | T970 1.1 节纯西游逃跑之灵模块（flee_spirit.gd 硬门控 not XTianqi.active） |
| `xiyou_t795_numbers.tscn` | T970 1.1 节纯西游大数显示模块（xiyou_number.gd，启封 tianqi=true 时 large() 恒空） |
| `xiyou_variants.tscn` | T970 1.5 节西游开局/宝宝/教派/轮回分支及启封不可达地图（Map055/221/224 与 2302/2303/2307 教派页） |
| `xiyou_variants_b.tscn` | T970 1.5 节西游开局/宝宝/教派/轮回分支及启封不可达地图（Map055/221/224 与 2302/2303/2307 教派页） |
| `xiyou_weak_challenge.tscn` | 西游弱者挑战一期（XWeakChallenge 技能 10357 与 Map157 混沌终战对照；启封弱者通关由 xiyou_tianqi_weak_clear 覆盖） |
| `xiyou_xmas_absorb.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xmas_achievements.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xmas_art.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xmas_core.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xmas_gear.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xmas_gear_battle.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xmas_lobby.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xmas_mount_battle.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xmas_rewards.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xmas_t808.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xmas_t844.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xmas_trial.tscn` | T970 1.1 节纯西游圣诞活动模块（xmas*.gd 硬门控 not XTianqi.active） |
| `xiyou_xufeng_release.tscn` | T970 1.1 节纯西游徐凤年重做模块（xufeng.gd；启封徐凤年由 xiyou_tianqi_xufeng 覆盖） |
| `xiyou_xufeng_rework.tscn` | T970 1.1 节纯西游徐凤年重做模块（xufeng.gd；启封徐凤年由 xiyou_tianqi_xufeng 覆盖） |
| `xiyou_xufeng_t585.tscn` | T970 1.1 节纯西游徐凤年重做模块（xufeng.gd；启封徐凤年由 xiyou_tianqi_xufeng 覆盖） |
| `xiyou_xufeng_t586.tscn` | T970 1.1 节纯西游徐凤年重做模块（xufeng.gd；启封徐凤年由 xiyou_tianqi_xufeng 覆盖） |
| `xiyou_yunxiao_heal.tscn` | T506 纯西游智能 AI 治疗+追击放行（battle/smart_ai.gd:307,396,419 硬门控 XTianqi.active 时跳过） |

#### 西游逐字节锁（1 场）

| 场景 | 移出理由 |
| --- | --- |
| `t892_west_diff.tscn` | T892 纯西游档文字零差异快照工具 |

### 二、复审与抽查后放回默认整套的场景（共 47 场）

| 场景 | 保留理由 |
| --- | --- |
| `xiyou_character_gear_help.tscn` | 核对发现 ui/help_card.gd:201,315 与 core/toji.gd:267 仍在启封调 XCharacterHelp 与 XGarou.relic_help_lines，放回默认整套 |
| `xiyou_cover_interp.tscn` | 配合保留的 xiyou_event_compare 一起留在默认整套（12.8s） |
| `xiyou_designation_plate.tscn` | XDesignationPlate 启封地图头顶名牌与存读/选线流光共用，仅11.3s，放回默认整套 |
| `xiyou_difficulty_enemy.tscn` | 测 XEnemy.difficulty_rates（tianqi_combat.gd:57直调）与敌人基础属性/掉率，仅13.8s，放回默认整套 |
| `xiyou_difficulty_notice.tscn` | XDifficultyNotice 启封直接展示五档档名（core/difficulty_notice.gd:79），仅10.8s，放回默认整套 |
| `xiyou_difficulty_troop.tscn` | 测 XBattleLogic.setup / XEnemy.setup / difficulty_rates（tianqi_combat.gd:57直调）与首领霸体，仅15.0s，放回默认整套 |
| `xiyou_dual_exclusive.tscn` | 核对发现 core/tianqi_jinran_forge.gd:61 仍调用 XEquipment.dual_blocked，xiyou_t771_weapon_rework 未覆盖它，放回默认整套 |
| `xiyou_enemy_warehouse.tscn` | 测 XEnemy.warehouse_rate()（core/enemy.gd 多处及 XTianqi.opening_commands 置 DCultyL1=true 均走），仅13.1s，放回默认整套 |
| `xiyou_event_compare.tscn` | 启封共用同一批1～36层地图与公共事件，4场按序号取余分片不可拆层，全留默认整套 |
| `xiyou_event_compare_b.tscn` | 启封共用同一批1～36层地图与公共事件，4场按序号取余分片不可拆层，全留默认整套 |
| `xiyou_event_compare_c.tscn` | 启封共用同一批1～36层地图与公共事件，4场按序号取余分片不可拆层，全留默认整套 |
| `xiyou_event_compare_d.tscn` | 启封共用同一批1～36层地图与公共事件，4场按序号取余分片不可拆层，全留默认整套 |
| `xiyou_floor_inherit.tscn` | core/tianqi_sect.gd:759 在启封默认开放15/20/25层传承人（Map032/116/147），放回默认整套 |
| `xiyou_hit_warehouse.tscn` | 测 itemHit/itemEva/itemCri 钳制与命中闪避暴击底子，仅14.4s，放回默认整套 |
| `xiyou_power_hidden.tscn` | 测 XPower.SHOW_POWER_UI=false 全页隐藏「战力」且无空条，启封共用且无其他全页扫描场，放回默认整套 |
| `xiyou_rules_d3.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3b.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3c.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3d.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3e.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3f.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3g.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3h.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3i.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3j.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3k.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3l.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3m.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3n.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3o.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_rules_d3p.tscn` | 保留难度3（普通，XTianqi.NUMERIC_LEGACY=3）整组16场锁共用伤害公式（覆盖全部162角色/632敌群/968技能/252529伤害行及最多3被动+3开战状态） |
| `xiyou_smart_ai_profile.tscn` | 核对发现 battle/smart_ai_profiles.gd:67,88,160 仍在启封中运行（T990/T889），仅19.0s，放回默认整套 |
| `xiyou_super_acquire.tscn` | 启封走 XItemMarks.can_acquire_item / recruit_actor_id（号角禁用/丹药下架），仅12.2s，放回默认整套 |
| `xiyou_super_deploy.tscn` | 启封共用 XItemMarks.can_deploy / enforce_party / 整队页，仅11.0s，放回默认整套 |
| `xiyou_t786_redeem_code.tscn` | 启封方桌执事卡勒斯有「输入兑换码」、里德走兑换码，放回默认整套 |
| `xiyou_troop_events.tscn` | 启封共用同一批1～36层敌群事件，全留默认整套 |
| `xiyou_troop_events_b.tscn` | 启封共用同一批1～36层敌群事件，全留默认整套 |
| `xiyou_troop_events_c.tscn` | 启封共用同一批1～36层敌群事件，全留默认整套 |
| `xiyou_troop_events_d.tscn` | 启封共用同一批1～36层敌群事件，全留默认整套 |
| `xiyou_troop_events_half.tscn` | 启封共用同一批敌群事件且锁随机选招敌群严格状态分支，留默认整套 |
| `xiyou_troop_events_sce.tscn` | 覆盖381条战斗技能公共事件 skillCE 且仅36.9s，留默认整套 |
| `xiyou_troop_events_sce_b.tscn` | 覆盖381条战斗技能公共事件 skillCE 且仅35.7s，留默认整套 |
| `xiyou_window_rects.tscn` | 测九页 XMVWindow 窗口布局回归，启封部分弹窗共用且仅14.8s，放回默认整套 |
| `xiyou_zhenqi.tscn` | 启封12个模块依赖 XZhenqi 底层表/接口，无启封专场逐条顶上且仅21.6s，放回默认整套 |
| `xiyou_zhenqi_break.tscn` | 启封共用 XZhenqi 闭关/试炼底层，无启封专场逐条顶上且仅19.7s，放回默认整套 |
| `xiyou_zhenqi_daofa.tscn` | 启封仍用真气数据与道法运行时钩子，无启封专场逐条顶上且仅15.0s，放回默认整套 |
| `xiyou_zhenqi_standin.tscn` | 启封多个模块读 XZhenqi.STAND_IN_GUARDIANS 且仅11.5s，放回默认整套 |

### 三、拿不准暂留默认整套的场景（共 30 场）

| 场景 | 暂留理由 |
| --- | --- |
| `xiyou_actor_advanced.tscn` | 测共用角色进阶 XAdvance，留着 |
| `xiyou_actor_book.tscn` | 测共用人物图鉴 XActorBook，留着 |
| `xiyou_actor_book_review.tscn` | 测共用人物图鉴窗口布局，留着 |
| `xiyou_affix_absorb.tscn` | 测 XAffixAbsorb 效果视图与存档往返，与启封武器吸取共用机制，留着 |
| `xiyou_battle_ui.tscn` | 测共用战斗画面与发行空壳开战冒烟，留着 |
| `xiyou_common_scripts.tscn` | 测共用公共事件脚本翻译 MVScript，留着 |
| `xiyou_dungeon.tscn` | 测共用副本事件解释器流程，留着 |
| `xiyou_entry_release.tscn` | 测发行入口与回退开关，留着 |
| `xiyou_fabao_rework.tscn` | 同时测天启篇法宝上限（TIANQI_TOO）与抽奖存档流（XLotteryRework.SAVED_STREAM），留着 |
| `xiyou_flow.tscn` | 测基础入口→存档→地图流转且被导出冒烟 export-smoke.yml 直接调用，留着 |
| `xiyou_formula_program.tscn` | 测共用伤害公式影子求值器 XFormulaProgram（虽用原版公式参照且约 84s，属伤害公式底子，留着） |
| `xiyou_guide.tscn` | 测共用修行指引（含天启篇烙印分支），留着 |
| `xiyou_heir116.tscn` | 测二十层传承人事件与公共事件学技能（启封包庚开放传承人），留着 |
| `xiyou_help_card.tscn` | 测共用说明卡引擎 XHelpCard，留着 |
| `xiyou_help_card_sections.tscn` | 测启封长说明卡分节，留着 |
| `xiyou_lobby_shops.tscn` | 测共用大厅商店事件，留着 |
| `xiyou_map.tscn` | 测共用地图通行判定引擎，留着 |
| `xiyou_save_page.tscn` | 测共用存档页引擎，留着 |
| `xiyou_shana_zhuanwu_attack.tscn` | 测 XBattler 普攻替换与武器解放交互，属共用战斗底子，留着 |
| `xiyou_star_warehouse_t810.tscn` | 测共用星级仓库筛选/排序/批量存取与防丢，留着 |
| `xiyou_status_page.tscn` | 测共用状态页引擎，留着 |
| `xiyou_status_power_panel.tscn` | 测 XPowerPanel→clone_battler→effect_program 预览链路且在选测对照 escapes 里兜底 state_effects，留着 |
| `xiyou_t622_pity.tscn` | 虽主测西游元素之王保底，也含魔冠 33 场保底，拿不准留着 |
| `xiyou_t707_seq_ce.tscn` | 测行动序列预约公共事件检查点，属共用战斗事件底子，留着 |
| `xiyou_t784_quality_top.tscn` | 测共用 XGear 品质计算与随机数消耗，拿不准留着 |
| `xiyou_t948_save_switch.tscn` | 测切档统一缓存清理链 XState.reset_save_caches，保护启封切档不串缓存，留着 |
| `xiyou_t989_edition.tscn` | 测 qifeng_edition 独立包与双版本隔离，留着 |
| `xiyou_ui_skin_card_p.tscn` | 测启封新皮肤图鉴三本，留着 |
| `xiyou_vegeta_tune.tscn` | 测 XVegetaTune 状态效果与读表机制，拿不准留着 |
| `xiyou_warehouse_crown.tscn` | 同时测西游档与启封档魔冠存取仓库（双方各走真写盘读档），留着 |

## 建议协调后续同步修改的规则文件（本车道按规矩未碰）

- `AGENTS.md`：按 D572 收口「改到原版移植来的底层逻辑时加跑 `--oracle` 对照」与西游零差强约束表述。
- `00_项目管理/规则/车道须知.md`、`00_项目管理/规则/进度审查与验证.md`、`00_项目管理/规则/多会话并行.md`：更新默认整套为 925 场（西游专用 153 场移至手动入口 `--xiyou-only` / `--include-xiyou` / `ci-xiyou/`），标明 `发行空壳.py check` 与 MV 探针/原版对照均已改为手动门槛（`--xiyou-gates` / `--oracle`）。
- `xiyou-design-docs/协作交接/公共规矩_v1.md`（私密仓）：如需同步第 2 条西游冻结与默认整套口径，由协调统一改并升版本号。

## 核查返修记录（对照 T1000_核查.md：P1-1、P1-2、P2-1、P2-2、P3-1、P3-2、P3-4）

- 已核对远端最新 `github/main`（`6f9d4ba9b`）已在本分支祖先链中；P3-3 接受不改；云端整套按协调派单留给合批一起跑（已附前序 925 场全绿 run `52734049736`，本轮新增 1 场启封隔离专项后默认整套为 **926 场**，全库 1,079 场，西游专用清单仍 **153 场**）。
- **P1-1 ＋ P1-2（表驱动启封隔离专项）**：新增 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_xiyou_isolation.tscn`（及 `.gd`、`.gd.uid`），留在默认整套、原 153 场西游专用测试照旧留在手动入口；文件头已注明「等启封拆成单独的包，西游代码整个去掉后，本场可以一起删」。二轮返修补齐 P1-2 三条圣诞调用处守卫（`core/achievement.gd:157`、`core/affix_absorb.gd:75`、`core/test_mode.gd:470`），本机单跑约 **11 秒**，基线 **`51/51` 全绿且 0 SCRIPT ERROR**，**50/50 独立生产门控逐一去掉全部实测必红**。
- **P2-2（配置与存档目录隔离 + 本机真实设置只读核查）**：专项开头已设 `XConfig.path_override`、`XSave.dir_override` 与 `XTestMode.*_override` 至 `user://test_xiyou_isolation/` 并在结束时还原，直接用 godot 跑也不会写本机真实设置。另只读核查了 Kyo 本机真实设置文件，均未被本次测试触碰：`KYO/再刷重制_开发/modes/xiyou/options.json`（mtime `2026-12-29 07:56:19`）、`KYO/再刷重制/modes/xiyou/options.json`（mtime `2026-12-21 16:12:41`）、`KYO/再刷天启篇_启封/modes/xiyou/options.json`（不存在）；之前本机实跑均套用了临时 `HOME`。
- **P2-1**：`03_再刷重制_Godot/07_开发环境/检查.sh` 已将 `补跑事件状态探针.py` 与 `事件空绿扫描.py --check` 挪回默认执行，并把 `事件空绿扫描.py --check` 改为在 `guards`/`tools`/`content` 段开头后台并行启动、段末 `wait` 汇合。
- **P3-1**：`并行测试.py` 与 `检查.sh --affected` 在传入点名名单同时带 `--include-xiyou` / `--xiyou-only` 时，明确打印「对点名名单不起作用」提示。
- **P3-2**：`并行测试.py` 与 `云端选测.py` 新增 `validate_legacy_xiyou_scenes`，清单里若写错场景名直接报错退出。
- **P3-4**：`检查.sh` 已将耗时 <1 秒的 `共性参照验收.py` 放回默认（`want content`）。
- **复测**：`工具回归.py` **29/29 全部通过（189 秒，退出码 0）**；`LegacyXiyouManifestTests` **3/3 通过**；`tests/xiyou_tianqi_xiyou_isolation.tscn` 基线 **51/51 通过（11.1 秒，0 SCRIPT ERROR）**；`git diff -- 03_再刷重制_Godot/01_Godot工程/modes/` 为空。

### P1-1 ＋ P1-2 门控逐一去掉必红验证表（共 50 处独立生产门控，50/50 实测必红）

注：`core/xmas_rewards.gd:122`（`XXmasRewards._xiyou_ok`）为双层门控（`XXmas.is_xiyou_save(s) and not XTianqi.active(s)`），专项已含 `xmas_rewards.xiyou_ok` 断言，主入口由 `core/xmas.gd:272` 守卫（共 51 条断言覆盖 50 处独立生产门控）。

| # | 专项断言 ID | 去掉的生产门控（`01_Godot工程/`） | 去掉后退出码 | 专项结果 | 抓到的失败项 | 用时 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `rift_alien.on` | `modes/xiyou/core/rift_alien.gd:96` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `rift_alien.on` | 10.2s |
| 2 | `state_effects.caocao_tianhu` | `modes/xiyou/core/state_effects.gd:956` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `state_effects.caocao_tianhu` | 10.0s |
| 3 | `state_effects.erudition_1450` | `modes/xiyou/core/state_effects.gd:961` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `state_effects.erudition_1450` | 10.5s |
| 4 | `state_effects.mystery_1446` | `modes/xiyou/core/state_effects.gd:965` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `state_effects.mystery_1446` | 10.1s |
| 5 | `raven.xiyou_mp_tune` | `modes/xiyou/core/raven.gd:85` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `raven.xiyou_mp_tune` | 10.0s |
| 6 | `yomi.no_counter` | `modes/xiyou/core/yomi_jingliu.gd:286` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `yomi.no_counter` | 10.4s |
| 7 | `xiyou_nerf.save_on` | `modes/xiyou/core/xiyou_nerf.gd:81` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `xiyou_nerf.save_on` | 10.1s |
| 8 | `xiyou_nerf.battle_setup` | `modes/xiyou/core/xiyou_nerf.gd:225` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `xiyou_nerf.battle_setup` | 10.3s |
| 9 | `xiyou_nerf.after_load` | `modes/xiyou/core/xiyou_nerf.gd:371` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `xiyou_nerf.after_load` | 10.4s |
| 10 | `xiyou_nerf.sync_gear` | `modes/xiyou/core/xiyou_nerf.gd:395` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `xiyou_nerf.sync_gear` | 10.3s |
| 11 | `hang_up.heartsteel_avail` | `modes/xiyou/core/hang_up.gd:67` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `hang_up.heartsteel_avail` | 10.2s |
| 12 | `rimuru.save_on` | `modes/xiyou/core/rimuru.gd:214` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `rimuru.save_on` | 10.4s |
| 13 | `zhenqi.combined_mult` | `modes/xiyou/core/zhenqi.gd:304` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `zhenqi.combined_mult` | 10.3s |
| 14 | `zhenqi.effective_rate` | `modes/xiyou/core/zhenqi.gd:313` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `zhenqi.effective_rate` | 9.6s |
| 15 | `zhenqi.display_rate` | `modes/xiyou/core/zhenqi.gd:320` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `zhenqi.display_rate` | 9.5s |
| 16 | `zhenqi.damage_mult` | `modes/xiyou/core/zhenqi.gd:338` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `zhenqi.damage_mult` | 9.3s |
| 17 | `magic_weapon.scale_active` | `modes/xiyou/core/magic_weapon.gd:106` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `magic_weapon.scale_active` | 9.3s |
| 18 | `help_card.fabao_feed_row` | `modes/xiyou/ui/help_card.gd:869` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `help_card.fabao_feed_row` | 9.6s |
| 19 | `help_card.legacy_note_fix` | `modes/xiyou/ui/help_card.gd:1026` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `help_card.legacy_note_fix` | 9.5s |
| 20 | `rift4_anim.guard` | `modes/xiyou/ui/rift4_anim.gd:487` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `rift4_anim.guard` | 9.2s |
| 21 | `rift.xiyou_mode` | `modes/xiyou/core/rift.gd:96` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `rift.xiyou_mode` | 10.0s |
| 22 | `rift.patch_map_stage4` | `modes/xiyou/core/rift.gd:239` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `rift.patch_map_stage4` | 9.7s |
| 23 | `rift_alien.enemy_status` | `modes/xiyou/core/rift_alien.gd:776` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `rift_alien.enemy_status` | 9.7s |
| 24 | `rift.backfill_from_save` | `modes/xiyou/core/rift.gd:152` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `rift.backfill_from_save` | 10.1s |
| 25 | `lobby_corruption.stage3` | `modes/xiyou/map/lobby_corruption.gd:462` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `lobby_corruption.stage3` | 9.7s |
| 26 | `honghuang_titles.on` | `modes/xiyou/core/honghuang_titles.gd:106` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `honghuang_titles.on` | 9.8s |
| 27 | `honghuang_monument.is_xiyou` | `modes/xiyou/core/honghuang_monument.gd:39` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `honghuang_monument.is_xiyou` | 9.6s |
| 28 | `xmas.is_xiyou_save` | `modes/xiyou/core/xmas.gd:272` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `xmas.is_xiyou_save` | 9.6s |
| 29 | `xiyou_number.large` | `modes/xiyou/ui/xiyou_number.gd:12` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `xiyou_number.large` | 9.4s |
| 30 | `xiyou_number.display_int` | `modes/xiyou/ui/xiyou_number.gd:58` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `xiyou_number.display_int` | 9.9s |
| 31 | `elemental_king.extra_element` | `modes/xiyou/core/elemental_king.gd:218` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `elemental_king.extra_element` | 9.7s |
| 32 | `elemental_king.battle_drops` | `modes/xiyou/core/elemental_king.gd:265` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `elemental_king.battle_drops` | 9.6s |
| 33 | `demon_crown.xiyou_fix` | `modes/xiyou/core/demon_crown.gd:534` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `demon_crown.xiyou_fix` | 9.7s |
| 34 | `demon_crown.pity_on` | `modes/xiyou/core/demon_crown.gd:845` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `demon_crown.pity_on` | 10.0s |
| 35 | `forge_books.save_on` | `modes/xiyou/core/xiyou_forge_books.gd:37` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `forge_books.save_on` | 9.7s |
| 36 | `forge_books.on_new_game` | `modes/xiyou/core/xiyou_forge_books.gd:133` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `forge_books.on_new_game` | 9.5s |
| 37 | `forge_books.on_learn_recipe` | `modes/xiyou/core/xiyou_forge_books.gd:140` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `forge_books.on_learn_recipe` | 9.6s |
| 38 | `forge_books.after_load` | `modes/xiyou/core/xiyou_forge_books.gd:152` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `forge_books.after_load` | 10.0s |
| 39 | `qilinxing.save_on` | `modes/xiyou/core/qilinxing.gd:96` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `qilinxing.save_on` | 9.9s |
| 40 | `qilinxing.on_new_game` | `modes/xiyou/core/qilinxing.gd:775` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `qilinxing.on_new_game` | 9.7s |
| 41 | `qilinxing.backfill` | `modes/xiyou/core/qilinxing.gd:781` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `qilinxing.backfill` | 9.9s |
| 42 | `qilinxing.sync_gear` | `modes/xiyou/core/qilinxing.gd:934` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `qilinxing.sync_gear` | 9.9s |
| 43 | `flee_spirit.is_xiyou` | `modes/xiyou/core/flee_spirit.gd:89` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `flee_spirit.is_xiyou` | 10.0s |
| 44 | `xufeng.save_on` | `modes/xiyou/core/xufeng.gd:169` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `xufeng.save_on` | 9.9s |
| 45 | `xufeng.after_load` | `modes/xiyou/core/xufeng.gd:355` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `xufeng.after_load` | 9.9s |
| 46 | `xufeng.sync_gear` | `modes/xiyou/core/xufeng.gd:401` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `xufeng.sync_gear` | 9.4s |
| 47 | `lobby_corruption.stage4` | `modes/xiyou/map/lobby_corruption.gd:468` | `1` | `TEST_RESULT={"passed":47,"total":48}` | `lobby_corruption.stage4` | 9.8s |
| 48 | `achievement.xmas_reward` | `modes/xiyou/core/achievement.gd:157` | `1` | `TEST_RESULT={"passed":50,"total":51}` | `achievement.xmas_reward` | 11.7s |
| 49 | `affix_absorb.stocking_mode` | `modes/xiyou/core/affix_absorb.gd:75` | `1` | `TEST_RESULT={"passed":50,"total":51}` | `affix_absorb.stocking_mode` | 11.3s |
| 50 | `test_mode.set_xmas_date` | `modes/xiyou/core/test_mode.gd:470` | `1` | `TEST_RESULT={"passed":50,"total":51}` | `test_mode.set_xmas_date` | 11.0s |

### P1-1 核查「没核」段落中确认无启封门控／无启封断言的场次清单（已重开逐场核对，共 10 场）

已重新打开逐行核对以下 10 场 `tests/*.gd`，确认均无任何启封存档门控断言（原误列的 `xiyou_xmas_achievements`、`xiyou_xmas_absorb`、`xiyou_xmas_t808` 三场已按 P1-2 补入隔离专项并实测必红）：

- 漩涡动画与纯西游剧情 6 场：`xiyou_rift4_anim_fx.tscn`（0 处）、`xiyou_rift3_anim.tscn`（0 处）、`xiyou_rift3_anim_player.tscn`（0 处）、`xiyou_rift3_anim_fx.tscn`（0 处）、`xiyou_rift2_canglong.tscn`（仅调 `XGojo.patch_*` 做静态数据准备，无启封门控断言）、`xiyou_rift3_xufeng.tscn`（0 处）。
- 洪荒其余 4 场：`xiyou_honghuang_curse.tscn`（仅过滤未开放占位角色，无启封门控断言）、`xiyou_honghuang_curse_battle.tscn`（0 处）、`xiyou_honghuang_reward.tscn`（仅过滤未开放占位角色，无启封门控断言）、`xiyou_empress_draw.tscn`（0 处）。（洪荒称号与洪荒碑的门控已收入 `honghuang_titles.on` 与 `honghuang_monument.is_xiyou`。）

## 交接板

- 下一步：合入后按上述清单同步规则文件；后续 T971 拆西游代码与素材时可直接复用 `03_再刷重制_Godot/07_开发环境/西游专用测试.json` 作为对照清单，同时可按需刷新 `云端测试耗时.json` 让 925 场铺满 16 分片进一步压低墙钟耗时。
- 用户试玩说明：无（仅测试与工程流程，未改动游戏代码或素材）。
- 需要用户决定：无。

## 进度账

- T1000 西游档冻结：0% → 100%（两留底分支已推且安全核查通过；153 场西游专用测试移出默认整套并留手动入口；西游零差与发行空壳门槛改手动；工具回归 29/29、三处共用代码破坏验证、云端 925 场默认整套全绿均通过）。

## 可优化（流程／工具／效率）

- 已做：用单一清单 `03_再刷重制_Godot/07_开发环境/西游专用测试.json` 统一驱动 `并行测试.py`、`云端选测.py`、`选测.py`、`检查.sh`（默认跳过 153 场，云端默认整套计费时长实测省 70.5～83.2 job-min，即 -19%～-22%），支持 `--include-xiyou` / `--xiyou-only` / `XIYOU_INCLUDE_LEGACY_TESTS=1` 一键回退或手动跑，且不改 `.tscn` 路径、零合并冲突。
- 建议：用最近一次全绿云端运行（`52734049736`）的实测耗时刷新 `03_再刷重制_Godot/07_开发环境/云端测试耗时.json`（预计收益：本次因旧种子耗时偏低，云端仅开了 11 片而非 16 片，刷新后 925 场铺满 16 分片预计可将整套墙钟从 36 min 压到 ~23～25 min；归工具/总装顺手做）。

## 动了的共用函数和开关

无（未改 `03_再刷重制_Godot/01_Godot工程/` 下任何脚本或素材）。

## 本分支提交

- `9306b079c` WIP：留底分支记录、西游专用测试清单与检查/门禁/选测/云端脚本改动落盘。
- `85a6878fc` 接续：按复审回收 47 场共用/启封相关测试，补齐 `测试选测.py` / `测试交付自检.py` 单测并跑通工具回归。
- `b58309aff` 定稿交付单 `00_项目管理/交付/luiluu_t1000.md`
- `6f4f906d6` 一轮返修：补 48 项表驱动启封隔离专项（47 门控必红）、挪回事件空绿并行与补跑探针及共性验收、补 P3-1/P3-2
- 本提交：二轮收口（P1-2＋P2-2）：启封隔离专项补齐 3 条圣诞调用处守卫（51 项/50 门控必红）、加 `XConfig.path_override` / `XSave.dir_override` / `XTestMode.*_override` 隔离，更正 10 场无启封断言清单并记录本机真实设置未改动核查结论（状态改为 `可合并`，补齐云端 925 场全绿对比、三处共用代码破坏验证与完整逐场列表）。
