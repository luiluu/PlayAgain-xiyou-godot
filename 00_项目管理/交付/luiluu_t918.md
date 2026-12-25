# 交付：luiluu/t918

- 车道／工作者：T918＋T919 芙空、咩咩子专属法宝和进阶零件（cc，claude-opus-5-6＋medium；公共规矩 v1.12）
- 状态：未完成（到线停手：会话出现上下文压缩，按公共规矩第 3 条停）

## 接续要点

分支 `luiluu/t918`＝t913（853eb53d6）＋main ec5045ca8＋t914，代码提交 6f2c4c2d0。原 `luiluu/t913` 没动。以下路径省略 `03_再刷重制_Godot/01_Godot工程/`。

### 卡一已写（代码 WIP，联动没有专项）

- `modes/xiyou/core/tianqi_fukong_relic.gd`（新）：护甲 8121 天赫龙核、8122 ·坠星、8123 ·黑脉、8124 万龙头骨，表外记录、仅启封档可见；`set_form(item, route)` 原地换形态；`sync_skull` 棘王换图标和卡面；`after_dive`／`after_detonate`／`start_qi`／`start_spikes`／`after_strip` 五条联动各有 `LINK_*` 开关；`PER_BATTLE` 是设计 2.1 的退法（两条改每场 1 次，卡面文字跟着换）。
- 挂点：`tianqi_fukong.gd`（开战龙气、`start_states` 补状态栏、`set_miemiezi_king`）、`tianqi_fukong_red.gd` 俯冲、`tianqi_fukong_alien.gd` 横扫引爆、`tianqi_miemiezi.gd` 开战棘刺和两招剥落、`battle_logic.gd`、`xdb.gd`、`xui.gd`。
- 每级成长照 T913 眼罩那组，两人主攻是物攻，把物攻、魔攻两项对调（atk 32、mat 15）。
- 本命表 `tianqi_data/jinran.json` 加 181（forms 8122、8123）和 182；`天启篇数据校验.py` 登记四个护甲号。
- 图标 10 张进 `content/tianqi/fukong_miemiezi_icons/01～10.png`，编号 360001～360010，顺序：龙核、坠星、黑脉、头骨、棘王头骨、荒魂、坠星火、黑脉翼骨、红光龙源、异化龙源。

### 已跑

- `语法检查.py` 通过；`天启篇数据校验.py` 通过；`--import` 通过。
- 旧专项：`xiyou_tianqi_fukong_k3` 过；k1、k2、`xiyou_tianqi_miemiezi_k4` 红 11 条，没逐条核原因：
  - k1、k2 共 5 条：`qi_start_0`、`thrust_blocked_at_0_qi`、`qi_1_state`、`qi_2_state`、`glide_qi_and_airborne`；看着是开战多 1 层龙气。
  - k4 共 6 条：`base_start_pressure_2`、`spike_plus2_and_splash`、`slash_lacer_full_others2_strip1`、`needles_6_hits_strip2_extra` 看着是新联动；`white4_crit_dmg_40`、`black_crit_rate_50`（得 0.8／1.1）**原因没查**，可能是棘刺多了、法宝属性或器灵词条，要先查清再决定改断言还是改代码。
  - 合并前的底子上没单跑过这几场，没有对照。

### 卡一剩下

1. 查清上面 11 条，旧专项按「不戴法宝」固定原断言，或改成新值。
2. 新专项 `xiyou_tianqi_fukong_relic`：五条联动（含每 2 回合 1 次、多目标只给引爆最多的一个、共生吸气和彗星终焉不算、棘王每场 1 次）、换形态后等级／经验／词条／宝珠／锁定不变、不能卖不能喂、存读档；`反向验证.py` 逐条关开关会红。
3. 提交卡一。

### 卡二（都没做），打算放 `core/tianqi_fukong_parts.gd`

- 表外物品 3421～3424（红光龙源、异化龙源、坠星火、黑脉翼骨），配方号 471、472；这些号在最近 30 条分支的代码和表里没人用。
- 掉落挂 `core/dungeon.gd` 的 `battle_finished`：地图 21、敌群 90、`XDungeon.inside(s)`，算整趟一次；档位读变量 450。进度写 `flags.tianqi.fukong`，随机用 `XTianqiRandom.drop_hash`。
- 「够 3 份」按持有＋3×已做零件算，避免做出一块后又继续掉。
- 铁匠接 `core/tianqi_jinran_forge.gd`（奈叶那条不动），确认框用 `XSkinConfirm`，默认停「取消」；制作页提示借 `core/crafting.gd` 的 `kept_hint`。
- 选路锁死：`XTianqiFukong.set_fukong_route` 已是红光或异化时要拒绝再改；k1～k3 会反复切路线，要给测试留口子。升阶成功后再调 `XTianqiFukongRelic.set_form`。

### 收尾还差

- 西游档同种子对照；强度（两人戴和不戴、三形态、10 种子中位，T889 新公式，芙空上限 348 万，超线开 `PER_BATTLE`）；35 级队打地下河四档胜率；电脑和手机截图；`发行空壳.py check`、`工具回归.py`、`选测.py main --list`、`交付自检.py`。
- 玩家文字照 T930 定稿；战斗日志三句是我自拟的（坠星回燃、黑脉搏动、头骨嘶鸣），**待小A 审**。
- 奉神老妪那句升阶指路属于卡三，本单没做。
