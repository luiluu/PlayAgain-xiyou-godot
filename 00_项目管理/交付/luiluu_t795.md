# 交付：luiluu/t795

- 车道／工作者：小o（co）
- 状态：进行中
- 基线：`6910d1c7f`（dev.1078）。

## 变更记录草稿

### 2026-12-12 【co·未经审查】西游档大数显示（dev.待定）

- 玩家可见：西游档百万起的伤害、治疗、生命、魔法、装备属性、金币和积分按科学计数法显示。可在「设置 → 大数显示」切回中文单位。
- 统一走 `XXiyouNumber`。旧界面按字段保留百万以下原格式；科学计数法归一化尾数并保留两位小数。大数样式按 `XTianqi.active()` 隔离，存档列表按每条存档自己的档位判断。
- 大数设置复用 `XConfig` 的布尔键 `codexScientificNumbers`，默认开启，在设置页用确定切换，左选科学计数法、右选中文单位，和其他界面偏好一起导入导出。
- 西游常规字体缺 11 个上标。`XiyouExponent-Regular.ttf` 从仓内 OFL Barlow 数字字形按 66% 缩放、上移 0.28 em 派生，附 Barlow 授权文本。原版 UI 和伤害飘字共用西游专用字体后备链。
- Boss 大数保留血条框的数字区域并走字体绘制；大数飘字上提，敌人血量与敌名分行。HP／MP 格和属性列按实际字宽排版。

## 验证

- 专项 `xiyou_t795_numbers` 50/50，真窗口截图轮 54/54。覆盖百万边界、负数、进位、京垓级与有限浮点上界、非有限值、两种设置、设置落盘重读、天启隔离、真实字体字形、道具堆叠豁免和显示入口。
- 已通过的回归含 `xiyou_battle_ui` 182/182、`xiyou_boss_hp_bar` 146/146、`xiyou_config_transfer` 67/67、`xiyou_drop_record` 26/26、`xiyou_fabao_card_t588` 130/130、`xiyou_gold_cap` 37/37、`xiyou_options_basic` 148/148、`xiyou_options_misc` 112/112、`xiyou_shop_buy` 8479/8479、`xiyou_shop_multi_sell` 95/95、`xiyou_status_page` 47/47、`xiyou_training` 188/188、`xiyou_ui_skin_hud` 112/112、`xiyou_hangup_options` 58/58、`xiyou_transfer` 53/53。工具快速回归 25 项通过，发行空壳 0，语法检查 1447 个脚本 0 问题。
- 本机 `检查.sh --affected 6910d1c7f` 运行记录位于 `03_再刷重制_Godot/04_验证/本地结果/任务/T795-affected-retry.log`。首轮包装器在进入 Godot 验证前退出，确认旧进程组已结束后重启。Godot 并发上限 2，全程用 `--audio-driver Dummy`。
- 没跑云端。按本单要求，云端全量留待换家核查后由总装随合批运行。
- Mac 真窗口，1280×720，使用专项生成的内存角色、商店和战斗数据。Windows 和安卓未实机运行。

### 截图

- `00_项目管理/交付截图/luiluu_t795/01-大数显示.png`
- `00_项目管理/交付截图/luiluu_t795/02-角色属性.png`
- `00_项目管理/交付截图/luiluu_t795/03-商店金币.png`
- `00_项目管理/交付截图/luiluu_t795/04-战斗飘字与血条.png`
- `00_项目管理/交付截图/luiluu_t795/05-切回中文单位.png`
- `00_项目管理/交付截图/luiluu_t795/06-法宝属性.png`

## 交接板

- 下一步：选测完成后交小A 换家核查和文字审，再由总装合批。
- 玩家可见文字待小A 审。「大数显示」「科学计数法」「中文单位」。
- 需要用户决定：无。

## 可优化

无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 | 逐处结论 |
| --- | --- | --- |
| `XDamagePopup.format_number`、`XBossHpBar.format_number`、`XDamageRecord.format_damage`、`XSideStatus.shield_text` | 按 `git grep -Fn` 查全名分别有 9、8、4、1 处外部引用，另有各模块内部绘制调用 | 飘字、旧血条和旧统计在西游档大数时换文字。天启皮肤和参照调用仍使用原单位，绘制以外的血条追赶与统计累加沿用现有代码。 |
| `XPower.format`、`XGuide.big_panel`、`XMapTransfer.format_hp` | `XPower.format` 有 22 处外部引用，`XGuide.big_panel` 由同文件四处调用，`XMapTransfer.format_hp` 有 2 处外部引用 | 只替换战力、真气、导航和首领预览的展示字符串，保留低于阈值及天启的原写法。 |
| `XTraining.line`、`XCasinoBatch.finish`、`MVInterpreter.run` | `XTraining.line` 的字面外部引用含 `lines` 共 11 处，`XCasinoBatch.finish` 同文件 3 处调用；`MVInterpreter.run` 原有地图事件消费方 | 修炼仅调整费用文字。赌场仅调整积分变化与门槛，抽次和券数用原格式。宝箱仅格式化金币来源，物品堆叠仍按原格式。 |
| `XConfig.ensure_loaded`、`XConfigTransfer.SETTINGS` | 调用方 51 处逐处按运行入口归并，含设置读写、画面与音量偏好、测试及配置迁移 | 新键缺省或无效时按默认，复用现有设置读写和导入校验。其他键处理分支不变。 |

## 本分支提交

- `d61b8385b` 数值显示、设置切换、字体、测试和六张实机截图。
- `126675aef` 补上宝箱收获金额入口和堆叠豁免断言。
- `4ea504fa2` 更新传送预览和设置列表的回归预期。
