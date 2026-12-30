class_name ReleaseEntry
extends RefCounted
## 正式入口（BI，Kyo 2026-11-05「游戏需要一个正式入口」；O-199）。
## 发行构建（导出时用 release 模板，OS.is_debug_build() 为 false）启动直接进西游标题，
## 不经过模式选择；调试构建（编辑器、测试、「macOS 验收」包）照旧先到入口菜单。
## 只按构建类型区分，不认命令行参数。
## 应用名「再刷一把：天启篇」是 Kyo 2026-11-05 16:06 指定的，所有平台发行包同名（取代原版名）。

const APP_NAME := "再刷一把：天启篇"
const DIRECT_MODE := "xiyou"

## 启封独立包（T989，D555／D556／D565）：同一份代码出两种包，只靠导出预设里的特征 qifeng_edition 区分，默认（没有这个特征）是西游版。
## 别处一律问 is_qifeng()，不直接查特征；唯一例外是 core/boot_patch.gd（它不能引用带 class_name 的脚本，自己查一次）。
## 存档目录、系统里的应用名由 project.godot 的 .qifeng_edition 覆盖项管，包名在导出预设里，都不用代码判断。
## 用特征而不用新的工程设置项：老整包装补丁后工程设置还是旧的，读新设置项会读空。
const QIFENG := "qifeng"
const QIFENG_NAME := "再刷天启篇：启封"
const QIFENG_FILE_NAME := "再刷天启篇_启封"  # 文件名里不带冒号
## 这个包是哪一版：""＝西游版，QIFENG＝启封。测试可以改。
static var edition := QIFENG if OS.has_feature("qifeng_edition") else ""

## O-199 开关：false 回退为发行构建也先显示入口菜单（重制原样）。
static var direct_title := true
## 只给测试用：把调试构建当成发行构建跑，验证发行分支。
static var simulate_release := false


static func is_release() -> bool:
	return simulate_release or not OS.is_debug_build()


static func is_qifeng() -> bool:
	return edition == QIFENG


## 玩家看到的应用名（窗口标题、标题页右下角）。
static func app_name() -> String:
	return QIFENG_NAME if is_qifeng() else APP_NAME


## 导出给玩家的文件（存档包、配置）名字开头；西游版照旧。
static func file_name() -> String:
	return QIFENG_FILE_NAME if is_qifeng() else "再刷一把"


## 发行构建是否跳过入口菜单、直达标题；启封包不管哪种构建都没有版本选择。
static func skips_menu() -> bool:
	return direct_title and (is_release() or is_qifeng())
