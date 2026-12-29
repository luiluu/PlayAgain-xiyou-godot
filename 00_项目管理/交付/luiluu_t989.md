# 交付：luiluu/t989

- 车道／工作者：cc（claude-opus-5-6＋medium，P8）
- 状态：进行中

## 方案（一页）

**怎么区分**：同一份代码，导出预设的 `custom_features` 带不带 `qifeng_edition`。不带＝西游版（默认，开发、测试、三个发行预设都不带）；带＝启封独立包（新加的三个「启封」预设）。

**谁来读**：代码只有两处查这个特征，其余一律问 `ReleaseEntry.is_qifeng()`。

| 位置 | 为什么 |
| --- | --- |
| `core/release_entry.gd` 的 `edition` | 总入口 |
| `core/boot_patch.gd` 的 `edition` | 它在补丁载入之前运行，引用别的类会让那个类没法打补丁，只能自己查 |

存档目录和应用名走 `project.godot` 的 `.qifeng_edition` 覆盖项，包名写在预设里，都不用代码判断。

**没用「新工程设置项」来区分**：玩家手上的西游整包装补丁后，工程设置还是旧的，新设置项会读空，更新清单就会对不上。导出特征在老包里查得到「没有」，结果就是西游版。

| 项 | 西游版（没动） | 启封独立包 |
| --- | --- | --- |
| Mac／安卓标识 | `local.kyo.remake` | `local.kyo.qifeng` |
| 应用名、窗口名 | 再刷一把：天启篇 | 再刷天启篇：启封 |
| 产物文件名 | `再刷一把_天启篇*` | `再刷天启篇_启封*` |
| 电脑上的数据目录 | `KYO/再刷重制` | `KYO/再刷天启篇_启封` |
| 更新通道 | 原来四个地址 | 空的占位，不联网 |
| 更新清单 | 只收没有 `edition` 的 | 只收 `"edition": "qifeng"` 的 |
| 补丁登记 | 内容照旧；带 `edition` 的不认 | 写 `"edition": "qifeng"`；没有的不认 |
| 版本名、底包起算号 | `build_info.json` 最外层 | `build_info.json` 的 `qifeng` 一项（还没定，现在显示开发编号） |
| 发行锁 `XTianqi.RELEASE_OPEN` | false | true |
| 导出文件标识 | `org.kyo.xiyou.remake` | `org.kyo.tianqi.qifeng` |

底包号仍取各自整包的开发编号。两个包可能碰巧同号，所以靠上面的 `edition` 区分，不靠号码错开。

## 变更记录草稿

## 2026-12-29 【cc·未经审查】启封独立包第一段：标识、存档、更新和西游版分开（dev.待定）

- 同一份代码可以出两种包：默认出西游版；用三个「启封」预设出独立包。两边的应用标识、数据目录、更新通道、导出文件标识都不同。
- 启封独立包开机直接进启封标题，「新的游戏」是启封开局，没有版本选择；西游正式包仍锁着启封。
- 启封包只收启封开局的存档。西游版（含已经发出去的老包）本来就不收启封的导出文件。
- 出包审计多查一条：西游正式包带了 `qifeng_edition` 就不出包。
- 新工具 `07_开发环境/启封测试包.py`：本机出启封测试包，并和西游包放进同一个临时用户目录实跑。
- 玩家可见：无（启封包还没发布）

## 交接板

- 下一步：小A Neon 核查 T989；T971 接剩余清单
- 用户试玩说明：无
- 需要用户决定：无

## 动了的共用函数和开关

结论对每一行都一样的部分：西游版 `edition` 为空，新加的判断全部落空，走原来的路。

| 函数／开关 | 调用方（`git grep`，core＋modes＋scenes） | 逐处结论 |
| --- | --- | --- |
| `XTianqi.RELEASE_OPEN` | 调用方 43 处逐处结论 | 都写成「开放，或不是发行构建」；西游版仍是 false，不变；启封包 true，等同开发版 |
| `XAlienBattle.hidden` | 调用方 13 处逐处结论 | 主菜单、皮肤菜单、异化装备、漩涡、`alien_hide` 各入口；西游版照旧隐藏，启封包照开发版显示 |
| `ReleaseEntry.skips_menu` | 调用方 6 处逐处结论 | 入口、返回键、回菜单、标题两处；只多了启封包恒为 true |
| `XUpdateCheck.parse` | 调用方 1 处逐处结论 | `pick_best`；没有 `edition` 的清单照旧收 |
| `BootPatch.prepare`／`apply` | 调用方 3 处逐处结论 | 只在 `_init` 用；没有 `edition` 的登记照旧 |
| `XUpdateInstall.register` | 调用方 5 处逐处结论 | 西游版写出的登记一项不多 |
| `XUpdateClient.release_version`／`release_base_from_build_info` | 调用方 5 处逐处结论 | 西游版仍读最外层 |
| `XForceUpdate.wanted`、`XUpdateClient.auto_check` | 调用方 14 处逐处结论 | 只多了「没有通道地址就不查」；西游版有四个地址 |
| `XSaveTransfer.read_import`／`import_to`／`export_text`／`parse_import`／`file_name` | 调用方 13 处逐处结论 | 西游版标识、文件名、收拒都不变；启封包只收启封档 |
| `XFeedback.info_line`／`export_saves` | 调用方 4 处逐处结论 | 西游版文字不变；常量 `ZIP_PREFIX` 去掉，测试里那一处已改 |
| `XTianqiHorsemenArt.preload_line` | 调用方 4 处逐处结论 | 西游发行包照旧跳过，启封包照开发版预载 |

## 没做／偏离

- **安卓没有装机实测**。本机没有模拟器镜像，真机要 Kyo 同意，云端模拟器会把包传出去，跟派单冲突。只查了包名、应用名、provider 和签名。
- Windows 预设已加，本机没导出、没跑。
- 测试包是明文包：关了资源加密，没注入存档封存密钥，没碰任何密钥。所以「加密加封存」的启封包没测。

## 合并时会撞的三处

`luiluu/t987` 撞三处，`batch/qifeng-1229a` 撞前两处，都是相邻行：

| 文件 | 怎么合 |
| --- | --- |
| `core/boot_patch.gd` 的 `prepare` | 两边都留；我加的那句 `return` 改成 `return true` |
| `modes/xiyou/core/xconfig_transfer.gd` | 用对方的，把文件名里的 `"再刷一把配置_%s.txt"` 换成 `ReleaseEntry.file_name() + "配置_%s.txt"` |
| `core/update_install.gd` 的 `register` | 用对方的 `_save_state(st)`，前面保留 `_mark_edition(st)` |

## 玩家可见文字（待小A 审）

| 文字 | 哪里 |
| --- | --- |
| 再刷天启篇：启封 | 应用名、窗口名、标题页右下角（D565 已定） |
| 这不是《再刷天启篇：启封》的存档，不能导入 | 启封包导入西游存档时 |
| 再刷天启篇_启封_存档01_日期.json | 启封包导出存档的默认文件名 |
| 再刷天启篇_启封_存档_日期.zip | 启封包反馈问卷附的存档包 |
| 再刷天启篇_启封配置_日期.txt | 启封包导出配置的文件名 |

## 可优化（流程／工具／效率）

- 无

## 留给 T971 的剩余清单

1. 标题大字图还是「再刷一把」，要换成新名字。
2. 「检查更新」按钮还在，通道没开时点进去写的是「连不上更新服务器」。要么藏掉，要么换一句话。
3. 开放更新通道：填 `XUpdateClient.QIFENG_URLS`；`发布补丁.py` 要支持启封的目录和 `edition` 字段；定是否单独一把更新私钥。
4. 定启封的发行版本名，写进 `build_info.json` 的 `qifeng` 一项（`releaseVersion`、`releaseBase`）。
5. 启封用自己的存档封存密钥。现在两边若用同一把，玩家手动把启封的 `.ksv` 拷进西游目录，西游版解得开。
6. 正式出启封整包：`发行出包.py` 接上启封预设、加密、封存和安卓正式签名，并在安卓和 Windows 上实装。
7. 测试包打开证道；电脑版标题页也能导出存档。
8. 删西游档的代码、资源、设置项和跨档账本（T970 第一至四节）；删之前把西游档留成单独维护分支。
9. 开发构建两种包共用 `KYO/再刷重制_开发`；分仓库后再分开。
10. 反馈问卷和 QQ 群两个包现在共用，要不要分开由 Kyo 定。
