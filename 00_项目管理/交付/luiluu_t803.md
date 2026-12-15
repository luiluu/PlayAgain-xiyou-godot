# 交付：luiluu/t803

- 车道／工作者：T803 圣诞H 袜中藏珍＋混沌限一／cc 车道（Opus＋medium，P8）
- 状态：可合并
- 依据：D353～D374（D373 吸取混沌限一、D374 老专武只拦新吸）；设计稿 `重制设定/圣诞活动_v0.6_整理稿.md` 第三节红袜子行；接口审 `协作交接/核查报告/圣诞_接口审_小o.md` P1-4、3.3、第五节、第六节 H 行；设计审 `圣诞_设计审_小A.md` P1-4
- 底座：从 `luiluu/t798`（1c873170b，T798 圣诞C，含 T796 底座）开，再合入 `luiluu/t796` 最新 R2（1b79d66f6，合并提交 16fd28bf1，无冲突）
- 查重：`git log --all` 无 T803／袜中藏珍／混沌限一的已有提交

## 变更记录草稿

## 2026-12-15 【cc·未经审查】T803 圣诞活动 H 卡：红袜子袜中藏珍、D373 吸取混沌限一、D374 老档多混沌保留（dev.待定）

- 修改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/affix_absorb.gd`（`XAffixAbsorb`）：
  - 红袜子（`XXmas.ARMOR_STOCKING` 8216，神武栏）成为吸取目标，只在西游档：`is_stocking`、`wearer`（按实例引用在本档全部角色身上反查，含替补）、`wears_stocking`。
  - `capacity(e, s, who)`：红袜子按当前穿戴者等级 1／35／60 开 1／2／3 格；没穿或不是西游档 0 格。专武照旧按所属角色最高等级。
  - `view(e, s, who)`：多一个穿戴者参数（`XActor.equip_list` 传自己）；不带时按反查（说明卡等同口径）。开格值本来就参与缓存判过期，换人／升降级自动重建；高格只停用不清，换回恢复。
  - `slot_error(target, d, slot)`（新，写入前判）：红袜子三格不能存同一条（db＋id）；**D373** 要写的是混沌神话（深渊商人配置 `affixes.chaos`，按 db＋id 认）时，除目标格以外的已存槽（含未开放格）不能再有混沌；1→1 替换可以、原槽同条照常。专武和红袜子都管。
  - `absorb`：启封／空档对红袜子直接拒（「红袜子只能在西游档吸取特效。」）；圣冬雪夜灵影当材料拒（所有目标；`materials` 也排除）；红袜子没穿拒（「请先穿上红袜子。」）；再过 `slot_error`。都在扣材料、改槽之前，拒收时材料不扣、槽不变。成功后另刷新穿在替补身上的穿戴者被动，并通知 `listeners`（I 卡成就「满袜」接这里，参数 `s, target, slot, d`）。
  - **D374**：`view` 不截混沌数、`from_dict`／`after_load` 不清理，旧档已吸多条混沌照旧全生效、存读一致；非混沌照常换格；要先把多余混沌换成非混沌，才能再写别的混沌。
  - `targets` 背包与队员身上的红袜子也列出（没穿的只展示已存槽）。
  - 新回退开关：`STOCKING`（关＝红袜子不当目标、不给入口）、`CHAOS_LIMIT`（关＝不限混沌，回到改前）。
- 修改 `core/actor.gd`：`equip_list`／`stat_equips` 调 `view` 时把自己作为穿戴者传入；`_skill_ids_now` 在西游档穿着红袜子时列出 10455「专武·特效吸取」作入口（没学 10455 也行，脱下就不列）。
- 修改 `ui/merchant29_page.gd`：首页说明加「红袜子按穿戴者等级开放、混沌神话最多一条」；槽位行对红袜子写「穿戴者 N 级开放」、没穿写「穿上后开放」、已存但被停用的格写「特效名（…后生效）」；选特效那层对会被拒的特效（红袜子重复、混沌限一）先灰掉并在说明里写原因（写入时仍会再判）。
- 新增专项 `tests/xiyou_xmas_absorb.gd`（57 项）。
- 天启篇：红袜子在启封档不开格、不能吸、不给入口、`to_dict` 不变；专武在启封本来就撤了（`_absorb_retired`），未改；`tianqi_weapon_absorb.gd` 未碰。
- 玩家可见：上面新增的提示和错误文字是草稿，待小A 文字审。

## 交接板

- 下一步：I 卡（成就）往 `XAffixAbsorb.listeners` 注册回调判「满袜」（红袜子三格都吸满：`XAffixAbsorb.absorptions(t)` 三格非空，`XAffixAbsorb.is_stocking(t)`）；G 卡做平安夜时穿戴者等级可用 `XAffixAbsorb.wearer(sock, s)`。
- 用户试玩说明：西游档穿上红袜子后，技能页出现「专武·特效吸取」，进去能看到红袜子，按穿戴者等级吸 1～3 条；混沌神话（专武也一样）新吸最多一条。玩家目前还拿不到红袜子（发放在 B 卡）。
- 需要用户决定：见「要 Kyo 定」。

### 要 Kyo 定

1. 入口位置（R1：Kyo 已定放技能页，不改）（偏离接口审建议，见「没做／偏离」）：现在走技能页 10455（穿袜即列），没在装备详情里加按钮。要改到装备详情另做。
2. （R1，复核 P3-3）红袜子自身解锁后能被专武当材料吃掉：设计稿只禁了灵影。建议红袜子也禁当吸取材料（全档唯一、禁卖禁喂，吃掉连吸的三格一起没）；没定前照现状。

## 没做／偏离

- 接口审建议「从装备详情进入」，我改走技能页 10455：装备页和物品页都没有现成的「对一件装备做操作」的入口能覆盖身上穿着的神武（物品页只列背包，装备页新界面没有指令窗），加按钮要动两套界面布局与像素对照；技能页那条路原版专武已在用、触屏能点、穿上就出现，最小改动。说明卡没加「去哪打开」的提示（红袜子特效行在 C 卡 `xmas_gear.gd` 的 `DEFS`，不在本卡文件内）——建议小A 审字时在那行补一句「穿上后在技能页「专武·特效吸取」打开」。
- 专武三格同条重复照原版允许（只对红袜子禁重复）；接口审只要求红袜子去重。
- 没做截图（界面只改了文字和灰显，无新布局）。

## 进度账

- 圣诞活动（西游档，天启篇零影响）：H 卡袜中藏珍与混沌限一完成并验过（本机专项＋云端选测）；平安夜在 G 卡、成就在 I 卡。

## 可优化（流程／工具／效率）

- （R1，复核 P3-4）原槽同条特效重吸照扣材料、槽不变（专武原版允许同条覆盖）；可改成同槽同条直接拦、不扣材料。
- `检查.sh --affected` 把 `core/actor.gd` 映射成战斗核心整组（本卡 553 个场景），本机 2 并行 30 分钟跑不完被停，只能上云。`actor.gd` 的小改（如本卡只加传参）可考虑按函数细分映射。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XAffixAbsorb.view`（加可选参数 `who`） | 7 处（`git grep -nE 'XAffixAbsorb\.view[[:space:]]*\(' -- '*.gd' ':!tests'`） | 调用方 7 处逐处结论：`actor.gd` 两处改传自己；说明卡、商人页、图鉴、新界面详情、新界面商人页 5 处不改，参数缺省时专武走原路径，红袜子按反查穿戴者（只在 UI，不在热路径）。 |
| `XAffixAbsorb.capacity`（加可选参数 `who`） | 外部 3 处＋内部 2 处（`git grep -nE 'XAffixAbsorb\.capacity[[:space:]]*\(' -- '*.gd' ':!tests'`） | 调用方 5 处逐处结论：全是商人页文字和内部；专武分支逻辑未改（`xiyou_affix_absorb` 82/82）。 |
| `XAffixAbsorb.can_absorb`（加可选参数 `s`） | 内部 2 处（`targets`、`absorb`） | 只有内部调用；专武分支未改。 |
| `XAffixAbsorb.absorb` | 1 处（`merchant29_page.gd`） | 新增拒收都在写入前；专武在无混沌冲突时路径与原来一致。 |
| `XAffixAbsorb.targets`／`materials` | 各 1 处（`merchant29_page.gd`） | `targets` 多列红袜子；`materials` 多排除灵影，其余不变。 |
| `XActor._skill_ids_now` | 7 处（`git grep -nE '_skill_ids_now[[:space:]]*\(' -- '*.gd' ':!tests'`） | 只在西游档且身上有 8216 时追加 10455，其余角色 id 表不变。 |
| `XAffixAbsorb.STOCKING`、`CHAOS_LIMIT`（新开关） | 新增 | 回退用；`CHAOS_LIMIT` 关掉的效果专项有测（`switch_off_no_limit`）。 |

## 验证

### 本机（前台，`并行测试.py`，全部 `--audio-driver Dummy`，Godot 同时最多 2 个）

- `xiyou_xmas_absorb`（新专项）：57/57。覆盖：没穿 0 格拒收不扣；穿上列 10455；1／35／60 级开格；红袜子重复拒收不扣；混沌第二条拒收不扣、槽不变；1→1 混沌替换；灵影不能当材料；换给 1 级角色只剩第一格生效、不清，换回恢复；存读往返槽与视图一致；启封复制件不开格、拒收、不列目标、不给入口、`to_dict` 不变；专武新吸混沌限一与 1→1；旧档两条混沌全生效、非混沌换格可、新混沌写进非混沌格或替换混沌都拒、先换掉多余混沌后可写；旧档多混沌存读一致；`CHAOS_LIMIT` 关掉不限。
- `xiyou_affix_absorb` 82/82、`xiyou_equipment_clone_state` 9/9、`xiyou_tianqi_equip_roundtrip` 7/7、`xiyou_xmas_gear` 76/76、`xiyou_xmas_core` 59/59。
- `语法检查.py`：1458 个 .gd，0 个问题。
- `检查.sh --affected 16fd28bf1`（本机）：非 Godot 检查全过（回退开关覆盖、探针登记、天启篇存档字段、随机守卫）；Godot 选中 556 个场景，2 并行跑到 29/556 时被 30 分钟时限停掉，改走云端。

### 云端选测（`--affected 16fd28bf1 --cloud`）

- 运行页：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49571155024 （提交 ad3b31c0b，工具把基准取成本机已验的 1c873170b＝T798 头，所以连 T796 R2 合并的改动一起选了）。`gh run watch` 前台等完：completed success；`云端选测.py wait` 汇总：557 个场景、16 片全部通过，最长一片 18.1 分钟。
- 偶发：`xiyou_xmas_gear`（并行失败、单跑通过，工具算通过；本机单跑 76/76）。
- `检查.sh` 本轮第一次 `wait` 时撞上 GitHub 连接重置，报了「云端选测未通过」，是取结果失败不是测试失败；重新 `wait` 拿到上面的通过结果。

## 截图

- 不涉及（只改文字与灰显，无新布局、无美术）。

## 本分支提交

- `16fd28bf1` 合入 luiluu/t796（R2）
- `93be7a24f` T803 圣诞H：红袜子袜中藏珍＋D373 混沌限一＋D374 老档多混沌保留；专项 xiyou_xmas_absorb
- `2ca5650a1` 补 xiyou_xmas_absorb.gd.uid
- `ad3b31c0b` 交付单
- 本提交：交付单补云端结果

## R1 返修（cc，Opus＋medium；依据私密设计仓 协作交接/核查报告/T803_复核.md 247bcecc，小A 退回 P2×2）

### P2-1 替补穿红袜子：口径统一（替补也能吸）

- `affix_absorb.gd` `absorb()` 目标持有判定：红袜子另按 `wearer(target, s) != null` 放行（`wearer` 本来就遍历全部已建档角色）。这样 `wearer`／`capacity`／`targets(s, 替补id)`／`slot_rows`／`absorb` 同一口径，吸后给替补 `refresh_passive()` 的那两行不再是死代码。专武判定不变（仍是背包或队员身上）。
- 专项 `_test_stocking` 换人那段改成 `s.remove_actor(70)`，用不在队里的已建档角色穿（原来 `add_actor` 会入队，换人测试其实没碰到替补，所以 R0 没测出来）。新增 `bench_not_member`、`bench_target_listed`、`bench_absorb_ok`（扣材料、写槽 0）、`bench_passive_refreshed`（替补被动缓存重建）、`bench_view_applies`、`bench_restore_slot0`（换回原条，后续断言不变）。
- 材料侧 `_worn` 不用改：材料必须 `_in_bag`，替补身上的装备不在背包，本来就过不了。

### P2-2 灵影禁当材料与 STOCKING 解耦

- `_spirit_blocked(e)` 改成 `XXmas.is_spirit_mount(real(e))`，不再挂 `STOCKING`；`materials` 与 `absorb` 两条路径都走它，对专武、红袜子一律拦。文件头注明「不受 STOCKING 开关影响」。
- 专项 `_test_weapon` 新增：`STOCKING = false` 时 `w_spirit_has_extras`、`w_spirit_not_material_stocking_off`、`w_spirit_reject_stocking_off`（拒收、灵影仍在背包、专武槽不变），测完开关复原。

### P3

- P3-1 入口放技能页：Kyo 已定，不改。
- P3-2 文字：顺手修了「穿上后开放后生效」语病（红袜子没穿、槽 1 已存特效时改写「（穿上后生效）」）；`（3／0条）` 已存多于开放的显示、未穿时槽 2／3 的说法，留给小A 文字审一起定。
- P3-3 红袜子自身能当专武材料：设计稿没写，算新规则，没改，进「要 Kyo 定」：红袜子全档唯一、禁卖禁喂，建议一并禁当吸取材料（被吃掉就连吸的三格一起没了）。
- P3-4 原槽同条混沌重吸照扣材料：专武原版允许同条覆盖、接口审也说原槽同条照常，没改；进「可优化」：可考虑同槽同条直接拦（「该槽已是这条特效」）不扣材料。

### R1 验证（本机，`并行测试.py --jobs 2`，Dummy 音频）

- `xiyou_xmas_absorb` 66/66（R0 57 条＋9 条新断言）；把两处修复临时退回旧写法跑一次，新增 6 条断言失败（bench_absorb_ok／passive／view／restore、w_spirit ×2），恢复后全过——确认新断言能抓到原问题。
- `xiyou_affix_absorb`、`xiyou_equipment_clone_state`、`xiyou_tianqi_equip_roundtrip` 全过（日志批次 `20261215_165012_vptyjjx9`）。
- `语法检查.py --root .`：1458 个 .gd，0 个问题。
- `发行空壳.py check`：116 个脚本、1284 个函数都有（规则 2 的 return true 警告是原有的，本单没动天启篇）。
- 天启篇零改动：只动 `affix_absorb.gd`、`merchant29_page.gd`、`tests/xiyou_xmas_absorb.gd`。
