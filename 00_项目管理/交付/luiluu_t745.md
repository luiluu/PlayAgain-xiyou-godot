# 交付：luiluu/t745

- 车道／工作者：T745 西游档「头顶」装备层数异常（小A，Neon＋high，P9）；R1 返修 cc（Opus＋high，小A 车道已满由 cc 接手）
- 状态：可合并

## R1 返修（小o 核查报告 `协作交接/核查报告/T745_核查报告.md`，P1×3、P2×3、P3×1 逐条闭环）

依据仍是 D326；下列取舍都在 D326 范围内（防复制、防洗减半、跨设备导入），没有新的待拍板项。

| 条 | 问题 | 改法 | 回归用例（`xiyou_t745_crown`） |
| --- | --- | --- | --- |
| P1-1 | 跨档取出后穿着打赢、不存档读档：B 多一件新 UID 头顶，同时原件退回仓库 | 跨档取出那件带 `_codexCrownStarIn`，收编时账本那条记 `star`；重放（`_grant`）遇到 `star` 条目而存档里没有那件就**不补发**——这种头顶只认存档里的实物，提交边界跟着存档走（没存档／存档失败＝O-222 退回原件，存档成功＝只留目标档新签件） | `r1.commit.*`：未存档读档、存档失败（格子被目录占住）后读档、正常存档后读档三条路径；A 读回自己档不凭账本补出 |
| P1-2 | 同档在两台设备分叉后，revision 高的包整份覆盖本机，洗掉本机死亡减半、卖出、保底 | 不再比 revision。每次改本档账本换一个随机 `tip`；导出时把当前 `tip` 记进 `anc`（祖先表，留最近 64 个，同时写回本机账本）。本机已有同档时**只有来档 `anc` 里有本机当前 `tip`**（来档是从本机这份接着打的）才整份换；否则按分叉保留本机账本、只导存档，层数照本机账本，不高于本机已结算值 | `r1.fork.*`：本机导出后没动过→正向同步；本机死亡＋卖出后导入 revision 更高的分叉包→减半、卖出、保底都留着，其它格同样；旧包重导不洗。原 `xfer.A_sync_newer_rev` 正是分叉场景，期望改为保留本机（`xfer.A_fork_keeps_local`） |
| P1-3 | 没档案编号的旧档（只靠旧档原文身份对账本）读回后，从仓库取回自己的无来源旧件被归 0 | 新增只读的 `_peek_profile_id`（显式编号→云裳别名→旧档原文身份，与 `profile()` 同序）；账本读不了或本档记录缺失时 `star_withdraw_blocked` 先不让取，原件留仓库，提示「"头顶"成长记录暂不可用，这件"头顶"先留在仓库里」 | `r1.legacy.*`：回退开关关着造旧件→打开读回→账本损坏时拒取且原件在仓库→恢复后取回保 UID 与层数、继续涨层 |
| P2-1 | 跨档取出后没存档又存回，仓库里变成缺旧 UID 的零层件 | `before_star_deposit` 收到取消的那笔取出（O-222 `undo`），UID 与快照不同时按快照放回来源档、原 UID、层数（说明与八项特性一起刷新）；写盘失败按 `rollback_star_deposit` 整组退回（含特性、说明） | `r1.cancel.*`：直接存回、打赢收编后再存回、写盘失败回滚（手上那件、`whToken`、取出事务都还在）后重试，A 取回保层 |
| P2-2 | 导入存档与账本单边成功 | `prepare_import` 改为只算不写的 `plan_import`；`import_to` 先写账本再写存档，账本写不进去不导入，存档写不进去用 `ledger_undo_point`／`restore_ledger` 把账本退回（原来没有就删掉）；带签名账本而本机账本读不了时直接不导入 | `r1.txn.*`：账本路径被占、存档路径被占（本机原无账本／原有别档账本）两向失败都回到原状，清掉占位后重试成功 |
| P2-3 | 封存关着时，只靠原文身份绑定的档导出明文包，同进程导回被拒 | 明文导出时把档案编号写进导出那份存档的 flags（游戏下次存档本来也会写上），两端按编号对得上；封存导出照旧原文一字不差 | `r1.plain.*`：同进程往返、换设备导入 |
| P3-1 | `after_star_withdraw` 在开关与档型判断前清来源标记 | 判断提前：开关关、天启档取出时什么都不动（来源标记留着） | `r1.marker.*`：开关关、天启档各取一次 |

- 变异核对：上面七处改法逐一临时改回，对应用例都会变红（P1-1 3 条、P1-2 5 条、P1-3 2 条、P2-1 5 条、P2-2 2 条、P2-3 1 条＋后续崩、P3-1 2 条），改回后 183/183。
- 动到的共用函数：`XDemonCrown.transaction`（西游档开关开时多写一个 `tip` 键，revision 照旧；`xiyou_demon_crown`／`_compact`／`_floor`／`xiyou_t622_pity` 全过）、`XDemonCrown._grant`（只多一个 `star` 条目判断，开关关照旧补发）、`XDemonCrown.before_star_deposit`（多一个可选参数 `undo`，唯一调用方 `XStarWarehouse.deposit_gear`）、`XStarWarehouse.withdraw_gear`（多一道 `star_withdraw_blocked`，非头顶、天启档、开关关恒放行）、`XSaveTransfer.import_to`／`export_text`（签名不变）。`prepare_import` 删除，全库无其它调用方（`git grep -n prepare_import` 为空）。
- R1 验证（本机，`pgrep -x Godot` 每次 ≤2，临时 HOME、`--audio-driver Dummy`、测试模式关）：`xiyou_t745_crown` 183/183、`xiyou_demon_crown` 106/106、`xiyou_demon_crown_compact` 48/48、`xiyou_t622_pity` 192/192、`xiyou_star_warehouse` 99/99、`xiyou_save_transfer` 47/47、`xiyou_save_seal` 127/127、`xiyou_warehouse_crown` 153/153、`xiyou_demon_crown_floor` 116/116、`xiyou_platform` 162/162；`语法检查.py` 0 问题、`发行空壳.py check` 通过、`工具回归.py` 全过。
- R1 云端选测：通过，基准 `1576659f6`、提交 `200e3d919`，33 个场景、2 片（最长 9.3 分钟），https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48050468854（前台 `云端选测.py wait` 等完）；`交付自检.py` 可以交付（快车道）。
- 玩家导出档复验（只读副本进临时 HOME，导出档是发行密钥封存的，探针按 `XSaveSeal.key_file_override` 原地读私密仓密钥、不复制；临时探针跑完即删，不提交；原件 sha256 前后一致）31/31：新设备导入两件保留 → 3 胜涨层 → 死亡减半 → 同机重导旧包不洗不复制；本机导出→别的设备多打 4 场→本机又死一次→导回本机按分叉保留本机层数；一件跨档存入新档取出、穿着打赢不存档读回只留仓库原件，原档取回保层；本机账本水位领先（`battlesDone=800`）读档对齐、3 胜恢复涨层。层数与 R0 报告一致（`5.2481/45.5491 → 8.2294/48.4096`，死亡 `→24.2048`）。

## 依据与口径

- 玩家反馈（Kyo 12-08 转）：①新开存档继承老存档「头顶」装备层数；②某个存档的「头顶」不加层数（附带一份玩家导出档实测复现）。
- D326（Kyo 12-08 事项 140 拍板，仅西游档，天启篇零改动）：
  - ① **方案 B（星级仓库 × 头顶＋孤儿收编）**：头顶仍可存星级仓库；存入时记来源档；本档取回保留原 UID 与层数；跨档（新档或别档）取出层数归 0 并清旧 UID（后续开战／存档重签本档新 UID）；仓库里修复前已存的无来源旧件取出时，若 UID 在本档账本里算本档，否则按跨档归 0；已受影响老档里外档 UID 的孤儿头顶，读档／开战／存档迁移按当前层数收编（不丢不白给），恢复正常涨层与死亡减半。
  - ② **跨设备存档导出／导入**：西游档导出（`XSaveTransfer`）附带本档头顶账本（封存导出加签名 `crownSealed`），导入时还原且不让重导旧包洗掉死亡减半；旧格式导出包（无附带账本）导入到缺该 profile 的设备时按①的孤儿收编规则恢复，不报错卡死。
  - ③ **方案 C1（备份覆盖主档／读旧备份档）**：读档／开战时若本档 `_codexCrownEncounterSeq` 落后于账本已结算水位（且当前序号不是战斗中强退留下的未结算残留行），自动对齐到已结算水位；下一场真打赢立刻恢复涨层与 Map162 掉落／33 场保底；层数严格照账本（不丢不白给），死亡减半、卖出移除、战斗中未结算残留行的防 SL 照旧。

## 根因排查与原版对照

1. **机制与原版口径**：
   - 「头顶」是防具 `7940`（`etypeId: 17`，备注 `<CodexDemonCrown>`，**无 `<PushDct>`**）。
   - 成长层数（`0～1000`）存在存档目录旁的独立账本 `crown_progress_v1.json`（封存启用时 `.ksv`，**不在 `options.json`**），按 `profiles[profileId].items[uid].bonus` 分档记录；存档内只记 `flags._codexCrownProfile`、`_codexCrownEncounterSeq`、`_codexCrownWorldDeathSeq`、`_codexCrownKnown` 与实例自身的 `_codexCrownUid`／`_codexCrownBonus`。
   - 对照冻结正式源 `app.nw/js/codex/runtime/installNativeDemonCrownRuntime.js`：原版设计本就是**每档独立 profile**（外置账本只用于防同档 SL 回滚），**并非**全局继承。全新开局不走星级仓库时不会自动共享老档 profile（临时 `HOME` 实测确认）。
   - 查重确认：T616（O-696 只修方桌仓库 `XWarehouse`）、T622（D302 保底计数在 `profiles[id].pity`，与 `items[uid].bonus` 分键存放无混用）、T548（层数窗口西游档恒 true）均未重复也未引入本问题。
2. **主根因 A（同时触发①与②，原版即存在）——经黄金大厅跨档星级仓库搬运「头顶」**：
   - 原版 `Armors.json` 7940 无 `<PushDct>`，`Star_Warehouse.js` 与重制 `XStarWarehouse` 均允许老档存入、新档取出，且存取均不处理 `_codexCrownUid` 与 `_codexCrownBonus`。
   - 现象①：新档取出后实例原样带着老档层数与全属性特性（临时 `HOME` 实测：老档 5 胜 `4.9900` 层存入，新档取出直接 `4.9900` 层）。
   - 现象②：`XDemonCrown._adopt()` 原只收编无 UID 的旧件，跨档头顶已带老档 UID 被跳过，而新档 `profile.items` 为空，战斗胜利 `finish()` 查 `n.items.get(老uid)` 为 `null` 静默跳过（无任何报错提示）；实测新档连胜 5 场、死亡、存读档再胜 1 场仍永久卡在 `4.9900` 层不涨也不减半。
3. **根因 B（导致②）——跨设备导入存档缺失 `crown_progress_v1`**：
   - 原 `XSaveTransfer`（O-208）导出只搬存档本身、不带头顶账本；导到另一设备后存档带着旧 `_codexCrownProfile`，本机账本查无此号，`after_load` 报 `此存档的"头顶"成长记录缺失`，`storage_error` 置位，八项倍率退回 `1.0` 且此后永不涨层。
4. **根因 C（导致②，实存档主因）——备份档覆盖主档／同档多格落后于账本水位**：
   - 备份档与主档共用同一 `_codexCrownProfile`；主档（或另一分支）把账本已结算水位 `battlesDone` 推高后，读回早期备份档或用备份档覆盖主档，虽然 `replay()` 同步了两件头顶和层数，但本档 `_codexCrownEncounterSeq` 远落后于 `battlesDone`，此后每场胜利在 `finish()` 均命中「已结算」被静默跳过，直到硬打数百上千场追平水位。

## 玩家实存档诊断与修前修后验证

（只读复制导出档到临时 `HOME`、关闭测试模式、`--audio-driver Dummy` 实测，未修改原件、未写入本机正式存档目录，不贴玩家私有数据。）

- **诊断结论**：该西游档内有两件穿戴在出战位第 17 栏的「头顶」（初始层数分别约 **5.2481%** 与 **45.5491%**），两件的 UID 均已在 `_codexCrownKnown` 中且实例号连续（同一轮 `replay()` 补发／同步进来），并非星级仓库外档 UID 孤儿件；存档自带 `_codexCrownProfile` 与 `_codexCrownEncounterSeq = 403`。
  - 在玩家本机（备份档覆盖主档、账本还在）：两件同步卡在 **路径 C**（`403 < battlesDone`，`XDemonCrown.finish()` 判为已结算而静默跳过）。
  - 导到新设备（无账本）：两件同步卡在 **路径 B**（`after_load` 报成长记录缺失、倍率退回 `1.0`、不涨层）。
- **修前 vs 修后实测层数（3 场真实 `XBattleLogic` 胜利＋1 次死亡）**：
  - **路径 C（模拟本机账本 `battlesDone = 800`）**：
    - 修前（`SEQ_CATCHUP = false`）：载入 `seq = 403` → 连胜 3 场后两件仍卡在 **`5.2481%` / `45.5491%`**（`seq` 空转到 406）。
    - 修后（`SEQ_CATCHUP = true`）：载入自动对齐 `seq = 800`，两件保留 **`5.2481%` / `45.5491%`**（不丢不白给）→ 连胜 3 场恢复涨至 **`8.2294%` / `48.4096%`**（`seq = 803`）→ 第 2 件穿戴者死亡准确减半至 **`24.2048%`**。
  - **路径 B（旧格式导出包导入无账本临时设备）**：
    - 修前：载入报错 `此存档的"头顶"成长记录缺失`，倍率归 `1.0000`，连胜 3 场卡在 **`5.2481%` / `45.5491%`**。
    - 修后：导入读档零报错，两件按孤儿收编保留 **`5.2481%`（倍率 `1.0525`）/ `45.5491%`（倍率 `1.4555`）** → 连胜 3 场涨至 **`8.2294%` / `48.4096%`** → 死亡减半至 **`24.2048%`** → 死后再次导入同一份旧导出包，层数仍维持 **`24.2048%`**（不洗死亡减半、不复制头顶）。

## 改了什么

- `modes/xiyou/core/demon_crown.gd`
  - 新增两个仅作用于西游档（`not XTianqi.active(s)`）的可回退开关：`CROSS_SAVE_FIX`（D326 ①②）、`SEQ_CATCHUP`（D326 C1）。
  - 星级仓库挂钩 `before_star_deposit`／`rollback_star_deposit`／`after_star_withdraw`：存入记 `_codexCrownStarSrc`（写盘失败回滚）；本档取回（含修复前无来源旧件但 UID 在本档账本里）保留原 UID 与层数并按账本同步；跨档取出清旧 UID、层数归 0 并刷新特性与说明（不提前写目标档账本，避免未存档退出经 O-222 退回产生幽灵件），后续开战／存档由 `_adopt` 重签本档 UID。
  - `_adopt`／`_idle` 扩展（仅西游档）：收编背包、身上及方桌仓库里「无 UID 或 UID 不在本档账本 `items` 中」的孤儿头顶，保留实例当前层数，并在账本 `profiles[id].adopted[old_uid] = new_uid` 记映射，确保未存档反复读旧档幂等（不复制件、不洗死亡减半、卖出后重读照删）。
  - 跨设备导出／导入辅助 `export_profile_bundle`／`validate_import_bundle`／`prepare_import`（R1 改为只算不写的 `plan_import`）：只读打包本档 profile（折叠后导出）；严格校验结构、范围与 `profileId`/`legacyKey` 绑定关系（防篡改、防嫁接别档）；导入时本机无该 profile 则还原，本机已有该 profile 时只在来档继承本机当前账本（R1：`tip`／`anc`）才整份更新、分叉保留本机；旧导出包（无附带账本）导到缺该 profile 的设备时由导入入口建空 profile 并清写入副本 `seq/world/known`，交由读档 `_adopt` 收编恢复，而直接删本机账本文件仍触发 `storage_error`。
  - 水位对齐 `_settled_watermark`／`_catchup_seq`（`after_load` 与 `begin` 调用，仅西游档）：若 `_codexCrownEncounterSeq` 落后于账本已结算最高水位且当前序号不是未结算残留行（`settled == false`），自动对齐到已结算水位。
- `modes/xiyou/core/star_warehouse.gd`
  - `deposit_gear` 写盘前调用 `XDemonCrown.before_star_deposit`、写盘失败调用 `rollback_star_deposit`；`withdraw_gear` 取出重编号后调用 `XDemonCrown.after_star_withdraw`。
- `modes/xiyou/core/save_transfer.gd`、`modes/xiyou/entry.gd`
  - 西游档 `export_text` 附带 `crownSealed`（封存模式，经 `XSaveSeal.seal` 签名加密）或 `crown`（明文模式）；天启档及无头顶记录的档不附加任何键。
  - `parse_import` 解封并校验 `crownSealed`（封存开启时不信任明文 `crown`）；`import_to(slot, data, crown = {})` 在写盘前调用 `XDemonCrown.prepare_import`（R1：`plan_import`＋先账本后存档、失败退回账本）；`entry.gd` 标题导入入口把 `got.crown` 透传给 `import_to`。
- 测试：新增专项 `tests/xiyou_t745_crown.gd`／`.tscn`（113 项，覆盖方案 B、孤儿迁移与未存档重读幂等、跨设备封存／明文／旧包导入、篡改与嫁接拦截、防洗死亡减半、方案 C1 备份覆盖与未结算强退行保护、天启篇隔离与两开关回退）；调整 `xiyou_demon_crown.gd`（原版参照）、`xiyou_demon_crown_compact.gd`（O-458 等价性）、`xiyou_t622_pity.gd`（C1 关／开双口径验证）显式设置 `SEQ_CATCHUP`。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDemonCrown.begin` | 114 处（`git grep -nE '[^[:alnum:]_]begin[[:space:]]*\(' -- '*.gd'`，其中 `XDemonCrown.begin` 为 `battle_logic.gd:256` 及魔冠专项） | 仅在西游档且 `SEQ_CATCHUP` 开时对齐落后已结算水位，未结算残留行跳过；天启篇与原版参照测试不受影响。 |
| `XDemonCrown.after_load` | 64 处（`git grep -nE '[^[:alnum:]_]after_load[[:space:]]*\(' -- '*.gd'`，其中 `XDemonCrown.after_load` 为 `xsave.gd:370` 及魔冠专项） | 仅在西游档收编外档 UID 孤儿件并对齐落后已结算水位；正常本档头顶零改动；天启篇不介入。 |
| `XStarWarehouse.deposit_gear` | 46 处（`git grep -nE '[^[:alnum:]_]deposit_gear[[:space:]]*\(' -- '*.gd'`） | 仅西游档且 `XDemonCrown.is_gear` 时写入来源档标记并在写盘失败时回滚；非头顶装备及天启篇零改动。 |
| `XStarWarehouse.withdraw_gear` | 28 处（`git grep -nE '[^[:alnum:]_]withdraw_gear[[:space:]]*\(' -- '*.gd'`） | 仅对头顶触发来源判别（西游档本档保留、跨档归 0 清旧 UID；天启篇只清私有标记不动层数）；其余装备零改动。 |
| `XSaveTransfer.export_text` | 25 处（`git grep -nE '[^[:alnum:]_]export_text[[:space:]]*\(' -- '*.gd'`） | 仅西游档且本档存在头顶账本时附带 `crownSealed`/`crown`；无头顶档及天启档包装字段完全不变（`xiyou_save_transfer` 47/47、`xiyou_save_seal` 127/127、`xiyou_platform` 162/162 通过）。 |
| `XSaveTransfer.parse_import` | 29 处（`git grep -nE '[^[:alnum:]_]parse_import[[:space:]]*\(' -- '*.gd'`） | 无 `crownSealed`/`crown` 的旧包原样返回 `{"data": ...}`；含 `crownSealed` 时验签与绑定匹配后额外返回 `crown` 键，向后兼容所有既有调用方。 |
| `XSaveTransfer.import_to` | 23 处（`git grep -nE '[^[:alnum:]_]import_to[[:space:]]*\(' -- '*.gd'`） | 新增默认参数 `crown: Dictionary = {}`，既有 2 参调用方全部兼容；仅西游档调用 `XDemonCrown.plan_import`（R1），无头顶档不新建账本文件；存档写失败时账本退回原样。 |

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化内容 | 理由 | 恢复方法 | 提出者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `modes/xiyou/core/demon_crown.gd` `XDemonCrown.CROSS_SAVE_FIX`、`SEQ_CATCHUP`；`modes/xiyou/core/star_warehouse.gd`；`modes/xiyou/core/save_transfer.gd`；`modes/xiyou/entry.gd` | 原版星级仓库跨档搬运「头顶」带走老档 UID 与层数且新档 `_adopt` 跳过导致永不涨层；导出存档不带头顶账本导致跨设备导入报错卡死；备份档覆盖主档后遭遇序号落后于 `battlesDone` 水位需空打追平才恢复涨层 | 仅西游档：星级仓库存头顶记来源档，本档取回保层数、跨档取出归 0 清旧 UID；已受影响孤儿件读档／开战按当前层数收编并防重读复制；导出附带签名头顶账本、导入还原且防重导旧包洗死亡减半，旧导出包缺账本按孤儿收编恢复；读档／开战自动把落后遭遇序号对齐已结算水位（未结算强退行不跳过）；天启篇零改动 | 玩家反馈头顶跨档继承与不涨层（D326 Kyo 12-08 事项 140 拍板方案 B＋跨设备导入＋方案 C1，T745） | `XDemonCrown.CROSS_SAVE_FIX`、`XDemonCrown.SEQ_CATCHUP` 分别设为 `false` | 小A（T745） | 保留 |

## 验证

- 本机专项（临时 `HOME`、`--audio-driver Dummy`、`XTestMode unlocked=false enabled=false`）：
  - `xiyou_t745_crown` 113/113（新）
  - `xiyou_demon_crown` 106/106、`xiyou_demon_crown_compact` 48/48、`xiyou_demon_crown_floor` 116/116、`xiyou_warehouse_crown` 153/153、`xiyou_t622_pity` 192/192、`xiyou_star_warehouse` 99/99、`xiyou_save_transfer` 47/47、`xiyou_save_seal` 127/127、`xiyou_platform` 162/162
- 玩家导出档实测（临时 `HOME` 只读复制）：路径 C 修前 `5.2481 / 45.5491` 3 胜纹丝不动 → 修后对齐水位、3 胜涨至 `8.2294 / 48.4096`、死亡减半至 `24.2048`；路径 B 跨设备导入无报错、3 胜涨至 `8.2294 / 48.4096`、死后重导旧包维持 `24.2048`。
- `语法检查.py`：1370 个 `.gd` 0 问题。
- `发行空壳.py check`：退出码 0（102 个脚本、1087 个函数都有）。
- `工具回归.py`：24 项全部通过（含回退开关覆盖）。
- 云端选测：通过，46 个场景、9 片（最长一片 8.1 分钟），基准 `e2336edeb6`，提交 `5b197e06a5`（之后只加交付单），https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48043348232（`gh run watch` 前台等完，conclusion `success`）。

## 变更记录草稿

## 2026-12-08 【小A＋cc·T745·未经审查】西游档「头顶」跨档继承与不涨层修复（D326 方案 B＋跨设备账本导入导出＋方案 C1 水位对齐）（dev.待定）

- D326（Kyo 12-08 事项 140），仅西游档，天启篇零改动：
  1. 星级仓库存取「头顶」（方案 B）：存入记来源档，本档取回保留原 UID 与层数，跨档（新档／别档）取出层数归 0 并清旧 UID（后续开战／存档重签本档 UID）；仓库已有无来源旧件按 UID 是否在本档账本判本档／跨档。
  2. 受影响老档外档 UID 孤儿头顶迁移：读档／开战／存档按实例当前层数收编进本档账本（不丢不白给），记 `adopted` 映射保证未存档反复重读不复制、不洗死亡减半。
  3. 跨设备存档导出／导入：西游档导出附带本档签名头顶账本（`crownSealed`／`crown`），导入还原；本机已有同档时只接受从本机当前账本接着打的包，重导旧包、别的设备分叉包都保留本机账本（不洗死亡减半、卖出、保底）；存档与账本一笔写、失败整体退回；旧导出包导到缺账本设备按孤儿收编恢复，不报错卡死。
  4. 备份覆盖主档／读旧备份档（方案 C1）：读档／开战若遭遇序号落后于账本已结算水位（且非战斗中未结算残留行），自动对齐到已结算水位，下一场真打赢立刻恢复涨层与 Map162 掉落／33 场保底，死亡减半与卖出移除防 SL 照旧。
- 回退开关 `XDemonCrown.CROSS_SAVE_FIX`、`XDemonCrown.SEQ_CATCHUP`（O-待定）；专项 `xiyou_t745_crown`（R1 后 183/183）及 9 项回归全过。
- R1（cc，小o 核查 P1×3／P2×3／P3×1）：跨档取出的头顶只认存档里的实物（未存档或存档失败读档不再多出副本）；同档跨设备分叉包不覆盖本机账本；无编号旧档按原文身份认本档、账本读不了时仓库原件先不让取；取出后未存档又存回按快照放回原件；导入的存档与账本一笔写；明文导出旧档可导回；开关关与天启档不清来源标记。
- 玩家可见：西游档「头顶」经星级仓库转到新档时层数会归零并正常重新叠层，本档存取不受影响；此前跨档、跨设备导入或备份档覆盖主档后卡住不涨层的「头顶」读档后保留已有层数并恢复正常成长，导出存档现在会一并带走本档「头顶」成长记录。

## 交接板

- 下一步：无新增
- 用户试玩说明：西游档「头顶」存星级仓库本档取回保留层数，跨档取出归零并可正常叠层；跨设备导出导入会自动携带本档头顶成长记录；此前跨档、导档或备份覆盖主档后不涨层的存档读档即恢复涨层且已有层数不丢。
- 需要用户决定：无

## 进度账

- 无变化（西游档线上玩家反馈修复）

## 可优化（流程／工具／效率）

- 无

## 待交叉核查

- R1 请小o 复核（cc 执行、Opus＋high）：逐条对照核查报告 P1-1～P3-1，重点 `XDemonCrown._grant` 的 `star` 不补发、`descends_from`／`export_profile_bundle` 的 `tip`／`anc`、`before_star_deposit` 的 `undo` 快照还原、`XSaveTransfer.import_to` 的先账本后存档与 `restore_ledger`。
- R0 请小o（co）换家重点核查：`modes/xiyou/core/demon_crown.gd`、`modes/xiyou/core/star_warehouse.gd`、`modes/xiyou/core/save_transfer.gd`、`modes/xiyou/entry.gd`（跨档星级仓库 O-222 回滚边界、孤儿件 `adopted` 幂等防复制、导出导入防篡改／防嫁接／防洗死亡减半、C1 水位对齐对未结算强退行的保护、天启篇零侵入）。

## 本分支提交

- 5b197e06a T745 西游档头顶跨档与不涨层修复（D326 方案 B＋跨设备账本导入导出＋方案 C1 水位对齐）；专项 xiyou_t745_crown 113/113
- 1576659f6 T745 交付单（小A）
- R1：cc「T745 R1 返修：小o 核查 P1×3／P2×3／P3×1 闭环」（代码、专项与本交付单同一提交）
