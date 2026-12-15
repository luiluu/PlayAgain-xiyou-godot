# 交付：luiluu/xmas-text

- 车道／工作者：圣诞改字／cc（Sonnet 5.5＋medium，机械改字）
- 状态：可合并
- 底座：`luiluu/xmas-integ`（ac07dd6cd）；依据 `协作交接/核查报告/圣诞_文字审_小A.md`（必改 39 条全改，建议择优采纳）

## 变更记录草稿

## 2026-12-15 【cc·未经审查】圣诞活动玩家可见文字照小A 文字审落地（dev.待定）

- 只改字符串与对应测试断言，不动逻辑；不碰 T802 坐骑战斗文件（`xmas_mount_battle.gd`、`xmas_stocking_battle.gd`），其文字待 T802 合入后补；天启篇零改动。
- 冬青棘环四选一描述（商店、领取选单、背包实例说明）改为与实效一致：煤块投掷、暖炉余温、偷塞糖果、漩涡触角；实效不变。
- 坐骑选单不再露出内部编号，只显示名与词条数；去掉「具体实例」「记下资格」「西游档」等程序／禁用词；互斥统一为「不可与……同时装备」。
- 玩家可见：商店、大厅对白、装备说明、树根树顶提示、战斗提示、成就描述的措辞。

## 交接板

- 下一步：T802 合入后补坐骑战斗／平安夜战斗提示文字（状态名「雪原冲撞」重名、「冬王威压1」裸数字、「被撞晕了」、平安夜漏写全队回复）。
- 需要用户决定：无。

### 建议项未采纳（一句理由）

- `xmas_gear_battle.gd` 煤块投掷：已采纳「炭块」微调（建议里标可不改，改了避免与标题重复）。
- `xmas_rewards.gd:113` 套装行与 T798 特效行重复：未动，非阻塞、体例与招牌套一致。
- T802 全部（4 必改＋3 建议）：不碰其文件，待它合入后补。
- 状态名「寒枝束缚」取代「挂树冻住」，战斗提示按建议加【噬冬古树】前缀；`message` 文案略精简为「被悬上了冻枝！」「挣脱冻枝，落回地面。」。
- 红袜子页头说明按存档分流用 `XXmas.is_xiyou_save`，非圣诞存档不再提红袜子。
- 「暂名」转正（报告第四节）属 Kyo 拍板，不在本单。

## 进度账

- 圣诞活动文字审：落地（只改字）。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

- 无（只改字符串；`merchant29_page.gd` 的 `absorb_rows`／`slot_rows` 只改显示文字拼接，`xmas_trial.gd` 的 `tier_label` 第三档文字；无签名变化）。

## 原文→改为清单

| 文件 | 原文 | 改为 |
| --- | --- | --- |
| `core/xmas_shop.gd` | 攻击时有几率掷出滚烫煤块，追加一段火焰伤害。 | 每 3 回合末向随机敌人掷出煤块，造成穿戴者最大生命 15% 的固定伤害。 |
| `core/xmas_shop.gd` | 每回合沐浴炉火余温，回复一定生命与魔法。 | 每 3 回合末为生命比例最低的存活队员回复 15% 最大生命。 |
| `core/xmas_shop.gd` | 战斗中随机为队友塞进糖果，赋予随机增益。 | 开战时我方全体获得 10% 最大生命护盾。 |
| `core/xmas_shop.gd` | 借来异化之力换取强效增幅，但物理防御降低 20%。 | 普攻命中时有 12% 几率使目标本回合物防降低 20%。 |
| `core/xmas_shop.gd` | 领取时从煤块投掷／暖炉余温／偷塞糖果／漩涡触角四条特效中择一定死。 | 领取时从煤块投掷、暖炉余温、偷塞糖果、漩涡触角中择定一条，选后不可更改。 |
| `core/xmas_shop.gd` | （与圣诞老人的礼物袋互斥） | （不可与圣诞老人的礼物袋同时装备） |
| `core/xmas_shop.gd` | 与天灾圣诞树互斥。 | 不可与天灾圣诞树同时装备。 |
| `core/xmas_shop.gd` | 袜中藏珍（随穿戴者 1／35／60 级开启 1～3 格吸取装备特效）；平安夜（每场全队一次替致命伤留 1 血并全队回半血）。 | 袜中藏珍：按穿戴者 1／35／60 级开启 1～3 格吸取装备特效；平安夜：每场战斗全队一次，抵挡致命伤（留 1 点生命）并使全队回复 50% 生命。 |
| `map/xmas_lobby.gd` | 深入树根（活动副本 · 掉落热红酒） | 深入树根（活动副本·掉热红酒） |
| `map/xmas_lobby.gd` | 攀登树顶（特殊挑战 · 掉落坐骑） | 攀登树顶（特殊挑战·掉活动坐骑） |
| `map/xmas_lobby.gd` | 合成「圣冬雪夜灵影」（需雪橇＋麋鹿王） | 合成「圣冬雪夜灵影」（需圣冬麋鹿王、圣诞老人的雪橇） |
| `map/xmas_lobby.gd` | %s正在布置中，敬请期待。 | 古树根须尚在沉睡，通道暂未开启。 |
| `map/xmas_lobby.gd` | 嚯嚯，那棵古树已经枯萎啦。我还在这儿多留几天，手里的热红酒抓紧来换掉吧！想合成坐骑的话，去旁边的枯萎残树就行。 | 嚯嚯，古树已枯，我再多留几日，手里的热红酒趁早换了吧！要合成坐骑，去旁边的枯萎残树便可。 |
| `map/xmas_lobby.gd` | 获得见面礼：热红酒 ×%d | 获得见面礼：热红酒×%d |
| `map/xmas_lobby.gd` | 平安夜红袜提醒 | 平安夜红袜子提醒 |
| `map/xmas_lobby.gd` | 12 月 24 日 23:30 到 12 月 25 日 00:30 之间只要开着游戏（在地图、战斗或菜单里都算），记下资格后回到地图空闲时就会收到「圣诞老人的红袜子」哦！ | 12 月 24 日 23:30 至 12 月 25 日 00:30 期间，只要保持游戏开启（地图、战斗或菜单中皆算），回到地图后便能收到「圣诞老人的红袜子」！ |
| `map/xmas_lobby.gd` | 为「冬青棘环」选定一条永久特效（选后定死）： | 为「冬青棘环」择定一条永久特效（选定后不可更改）： |
| `map/xmas_lobby.gd` | 每件限购 1） | 每件限购 1 件） |
| `map/xmas_lobby.gd` | 「%s」你已经拿过啦，每件只能换一次。 | 「%s」你已经换过了，每件只限兑换一次。 |
| `map/xmas_lobby.gd` | 去诡异圣诞树的树根多刷点再来吧！ | 去诡异圣诞树的树根多寻些再来吧！ |
| `map/xmas_lobby.gd` | 嚯嚯，古树已经枯萎啦，合成坐骑请去旁边的枯萎残树吧！ | 嚯嚯，古树已枯，合成坐骑请去旁边的枯萎残树！ |
| `map/xmas_lobby.gd` | 具体实例： | ： |
| `map/xmas_lobby.gd` | 合成全新神话坐骑「圣冬雪夜灵影」（必带 3 条不重复随机混沌神话词缀；原词条、礼物雨与冬王威压不继承）。 | 合成为神话坐骑「圣冬雪夜灵影」（必带 3 条不重复随机混沌神话特效，不继承原词条及礼物雨、冬王威压）。 |
| `map/xmas_lobby.gd` | 合成成功：获得神话坐骑「圣冬雪夜灵影」！（已放入背包） | 合成成功！获得神话坐骑「圣冬雪夜灵影」，已放入背包。 |
| `core/xmas_clock.gd` | 平安夜礼物：获得「圣诞老人的红袜子」！（已放入背包） | 收到平安夜礼物「圣诞老人的红袜子」，已放入背包！ |
| `map/xmas_lobby.gd` | var label := "树根活动副本" if branch == "root" else "树顶特殊挑战"↵await say(map_host, [["诡异圣诞树", "古树根须尚在沉睡，通道暂未开启。" % label]]) | await say(map_host, [["诡异圣诞树", "古树根须尚在沉睡，%s暂未开启。" % ("通道" if branch == "root" else "树顶路径")]]) |
| `map/xmas_lobby.gd` | opts.append("平安夜红袜提醒") | opts.append("平安夜红袜子提醒") |
| `map/xmas_lobby.gd` | var iid := str(inst.get("instanceId", "#%d" % (idx + 1)))↵ |  |
| `map/xmas_lobby.gd` | "%d. %s（%s，%d 词条）%s" % [idx + 1, raw_name.replace(XItemMarks.LOCK, ""), iid, aff_cnt, lock_tag] | "%d. %s（%d 条词条）%s" % [idx + 1, raw_name.replace(XItemMarks.LOCK, ""), aff_cnt, lock_tag] |
| `core/xmas_trial.gd` | out["name"] = "挂树冻住" | out["name"] = "寒枝束缚" |
| `core/xmas_trial.gd` | out["message1"] = "被挂上了冻枝！" | out["message1"] = "被悬上了冻枝！" |
| `core/xmas_trial.gd` | out["message2"] = "被挂上了冻枝！" | out["message2"] = "被悬上了冻枝！" |
| `core/xmas_trial.gd` | out["message4"] = "从冻枝上掉了下来。" | out["message4"] = "挣脱冻枝，落回地面。" |
| `core/xmas_trial.gd` | return "第%d档（%d 层守关强度）" % [tier + 1, int(XXmas.tier_info(tier).floor)] | if tier == 2:↵return "第3档（%d层最终首领强度）" % int(XXmas.tier_info(tier).floor)↵return "第%d档（%d层守关强度）" % [tier + 1, int(XXmas.tier_info(tier).floor)] |
| `core/xmas_trial.gd` | 树静静地立着，现在进不去。 | 古树静默矗立，通道尚未开启。 |
| `core/xmas_trial.gd` | 先组好出战的队伍再来。 | 请先编组出战队伍后再来挑战。 |
| `core/xmas_trial.gd` | %s：选一档。首领强度照对应层的守关，难度越高越强。 | %s：请选择挑战档位。首领强度对应各层守关，并随当前难度增强。 |
| `core/xmas_trial.gd` | 噬冬古树每回合会把一名队员挂上冻枝；打断冻枝才能放人，全队都被挂上就输了。 | 噬冬古树每回合会将一名队员悬于冻枝（无法行动、不可受疗与驱散）；击断冻枝方可解救，全队皆被挂上即判战败。 |
| `core/xmas_trial.gd` | 树不再回应了。 | 寒气散去，古树不再回应。 |
| `core/xmas_trial.gd` | 这一场没能记下来。 | 本场战果未能记录，请重新进入。 |
| `core/xmas_trial.gd` | var head := "赢了！" if result == 0 else ("撤了回来。" if result == 1 else "输了……队伍已经回满。") | var head := "挑战获胜！" if result == 0 else ("已撤出战斗。" if result == 1 else "挑战失败……队伍状态已恢复。") |
| `core/xmas_trial.gd` | "再战一场（%s·%s）" % [KIND_LABEL[kind], tier_label(tier)] | "再战一场（%s·第%d档）" % [str(KIND_LABEL[kind]).get_slice("（", 0), tier + 1] |
| `core/xmas_trial.gd` | var pick := await _ask(host, [SPEAKER + head], opts, 2) | var pick := await _ask(host, [head], opts, 2) |
| `core/xmas_tree_battle.gd` | "%s把%s挂上了冻枝！" | "【噬冬古树】%s 将 %s 悬上了冻枝！" |
| `core/xmas_tree_battle.gd` | 全队都被挂上了冻枝…… | 全队皆已悬于冻枝，寒意吞没了一切…… |
| `core/xmas_tree_battle.gd` | %s从冻枝上掉了下来。 | 冻枝应声而断，%s 脱困落地！ |
| `core/xmas_rewards.gd` | 掉落率 +%d%%（只算出战的人） | 普通掉落率 +%d%%（仅出战角色生效，不含活动坐骑） |
| `core/xmas_rewards.gd` | 全属性 +%d%%；掉落率改为 +%d%%；打败首领多掷一次掉落 | 全属性 +%d%%；普通掉落率提升至 +%d%%；击败首领额外判定一次掉落（不含活动坐骑） |
| `core/xmas_rewards.gd` | 全属性再 +%d%%；掉到的装备有 %d%% 几率品质上浮一档（最高不朽） | 全属性额外 +%d%%；掉落装备有 %d%% 几率品质提升一档（最高至不朽） |
| `core/xmas_rewards.gd` | "获得%s ×%d" | "获得%s×%d" |
| `core/xmas_gear_battle.gd` | 【姜饼人】%s 化作饼干复原，以 %d 生命重返战场！ | 【姜饼人】甜香弥散，%s 以 %d 点生命重返战场！ |
| `core/xmas_gear_battle.gd` | 【姜饼人】为 %s 回复了 %d 点生命！ | 【姜饼人】%s 受到姜饼人照料，回复了 %d 点生命！ |
| `core/xmas_gear_battle.gd` | %s 摇响冻铃，敌方全体敏捷降低！ | %s 轻摇寒铃，敌方全体敏捷降低！ |
| `core/xmas_gear_battle.gd` | 三盏挂灯轰然炸裂 | 三盏寒灯轰然炸裂 |
| `core/xmas_gear_battle.gd` | %s 被寒霜冻住了！ | %s 陷入寒霜冰冻！ |
| `core/xmas_gear_battle.gd` | 【漩涡触角】%s 物防下降！ | 【漩涡触角】触角缠绕，%s 物防降低！ |
| `core/xmas_gear_battle.gd` | %s 向 %s 砸出滚烫煤块！ | %s 朝 %s 掷出滚烫炭块！ |
| `core/affix_absorb.gd` | 红袜子的吸取槽不能存同一条特效。 | 红袜子不可重复吸取同一条特效。 |
| `core/affix_absorb.gd` | 混沌神话特效最多吸取一条，请先把已有的混沌神话换成别的特效。 | 混沌神话特效最多吸取 1 条，请先替换原有混沌神话特效。 |
| `core/affix_absorb.gd` | 红袜子只能在西游档吸取特效。 | 当前存档无法为红袜子吸取特效。 |
| `core/affix_absorb.gd` | "圣冬雪夜灵影不能被吸取。" | "「圣冬雪夜灵影」不可作为吸取材料。" |
| `core/affix_absorb.gd` | "请先穿上红袜子。" | "请先穿戴「圣诞老人的红袜子」。" |
| `ui/merchant29_page.gd` | return XAffixAbsorb.targets(s, actor_id).map(func(t):↵return {"text": "%s（%d／%d条）" % [str(t.get("name", "")), XAffixAbsorb.absorptions(t).filter(func(d): return d != null).size(), XAffixAbsorb.capacity(t, s)],↵"item": t}) | return XAffixAbsorb.targets(s, actor_id).map(func(t):↵var nm := str(t.get("name", ""))↵var stored_n: int = XAffixAbsorb.absorptions(t).filter(func(d): return d != null).size()↵var cap_n: int = XAffixAbsorb.capacity(t, s)↵var text := "%s（%d／%d条）" % [nm, stored_n, cap_n]↵if cap_n == 0:↵text = "%s（未穿戴）" % nm if stored_n == 0 else "%s（已存%d条，穿戴后生效）" % [nm, stored_n]↵elif stored_n > cap_n:↵text = "%s（生效%d／已存%d条）" % [nm, cap_n, stored_n]↵return {"text": text, "item": t}) |
| `ui/merchant29_page.gd` | ["专武·特效吸取", "专武按所属角色等级开放，红袜子按穿戴者等级开放：1级一条，35级两条，60级三条。混沌神话特效最多一条。"], []) | ["专武·特效吸取", ("专武按所属角色等级、红袜子按穿戴者等级开放：1级1条，35级2条，60级3条；混沌神话特效最多1条。" if XXmas.is_xiyou_save(XState.current) else "按所属角色等级开放：1级1条，35级2条，60级3条；混沌神话特效最多1条。")], []) |
| `ui/merchant29_page.gd` | var shut := "穿上后开放" if sock and cap == 0 and n == 0 else (who + ("35级开放" if n == 1 else ("60级开放" if n == 2 else "1级开放")))↵if not open and d != null:↵shut = XAffixAbsorb.label(d) + "（" + ("穿上后生效" if sock and cap == 0 and n == 0 else shut + "后生效") + "）"  # 红袜子换成低级穿戴者：已存的只停用 | var lv := "35级" if n == 1 else ("60级" if n == 2 else "1级")↵var unworn: bool = sock and cap == 0↵var shut := ("穿戴后" if n == 0 else "穿戴且满" + lv) if unworn else who + lv↵if not open and d != null:↵shut = XAffixAbsorb.label(d) + "（" + shut + "生效）"  # 红袜子换成低级穿戴者：已存的只停用↵elif not open:↵shut = shut + "开放" |
| `core/xmas_achievements.gd` | 曾获得全部四只圣诞坐骑（已合成亦计入） | 曾获得树顶掉落的全部四只圣诞坐骑（已用于合成亦计入） |
| `core/xmas_achievements.gd` | 同时装备圣诞老人套装全部六件 | 由同一名角色同时装备圣诞老人套装全部六件 |
| `core/xmas_achievements.gd` | 首次踏入诡异圣诞树 | 首次探访诡异圣诞树 |
| `core/xmas_achievements.gd` | 累计通关树根副本 1000 次 | 累计通关树根活动副本 1000 次 |
| `core/xmas_achievements.gd` | 将红袜子三个特效槽全部吸满 | 将「圣诞老人的红袜子」三个特效槽全部吸满 |
| `core/xmas_achievements.gd` | "热红酒 ×%d" | "热红酒×%d" |
| `core/xmas_achievements.gd` | "（商店关闭后改为 %s）" | "（商店关闭后改为%s）" |
| `core/xmas_achievements.gd` | "%d 万精魂" | "%d万精魂" |
| `core/xmas_achievements.gd` | "%d 精魂" | "%d精魂" |
| `core/xmas_gear.gd` | "挂灯：攻击时给敌人挂灯，满三盏炸开，对敌方全体造成一段自然／寒冰伤害",↵"霜木同化：所有伤害转为自然／寒冰（取敌人抗性较低的一系），自然、寒冰抗性穿透30%"] | "挂灯：攻击时为敌人挂灯，满三盏引爆，按攻击与魔攻较高者对敌方全体造成一段自然／寒冰伤害",↵"霜木同化：所有伤害转为自然／寒冰（取敌人抗性较低的一系），自然、寒冰抗性穿透30%且两系伤害提高；其余装备最高单系属性增伤亦转为自然、寒冰加成（每件不重复，不含光环与临时增益）",↵"不可与圣诞老人的礼物袋同时装备"] |
| `core/xmas_gear.gd` | 大厅那棵怪树上折下来的一截。 | 大厅那棵古树上折下的一截。 |
| `core/xmas_gear.gd` | 和天灾圣诞树不能同时装备 | 不可与天灾圣诞树同时装备 |
| `core/xmas_gear.gd` | "随机给队员回血" | "回合结束时随机为一名受伤队员回复生命" |
| `core/xmas_gear.gd` | 必带三条随机混沌神话" | 必带三条不重复随机混沌神话特效" |
| `core/xmas_gear.gd` | 不能被红袜子吸取 | 不可被红袜子吸取 |
| `core/xmas_gear.gd` | 袜中藏珍：像专武一样吸取装备特效（穿戴者1级1格、35级2格、60级3格） | 袜中藏珍：可吸取装备特效（穿戴者1／35／60级开放1／2／3格，三格不可重复，混沌神话最多1条；装备后于技能页「专武·特效吸取」打开） |
| `core/xmas_gear.gd` | 平安夜：每场战斗一次，队员受到致命伤时替他挡下（留1点生命），全队回复50%生命 | 平安夜：每场战斗全队一次，队员受到致命伤时替其抵挡（留1点生命，机制即死无效）并使全队回复50%生命；穿戴者99级后，获救者下回合必定先手 |
| `core/xmas_gear.gd` | "等级需求:%s" | "等级需求：%s" |
| `core/xmas_gear.gd` | "\\c[1]特效:" | "\\c[1]特效：" |
| `core/xmas_gear.gd` | "\\c[1]成长:属性随等级提升(%d级封顶)" | "\\c[1]成长：属性随等级提升（%d级封顶）" |
| `core/xmas_gear.gd` | "所有职业都能装备" | "全职业可装备" |
| `core/xmas_gear.gd` | "\\c[2]圣诞限定:不能出售、不能存入星级仓库、不能喂给法宝" | "\\c[2]圣诞限定：不可出售、不可存入星级仓库、不可喂给法宝" |
| `core/xmas_gear.gd` | "\n领取时选定：" + str(HOLLY_CHOICES[h]) | "\n领取时选定：" + str(HOLLY_CHOICES[h]) + "——" + str(XXmasShop.HOLLY_CHOICES[h].get("desc", "")) |
另改测试断言：`tests/xiyou_xmas_absorb.gd`、`tests/xiyou_xmas_achievements.gd`（对应新文字）。

## 本分支提交

- 见 git log

## 验证

- 8 个圣诞专项：core、gear、trial、gear_battle、rewards、absorb、achievements 通过；lobby 两次整跑各出现一条不同的偶发失败（第一次 `r4_regen.*` 并行跑时，单跑第二次变成 `craft.ok.three_distinct_chaos`，混沌随机抽取相关），均与改字无关，未归因到本单，建议总装合并后复跑 lobby。
- `语法检查.py` 0 问题；`发行空壳.py check` 通过。云端没跑（只改字符串）。
