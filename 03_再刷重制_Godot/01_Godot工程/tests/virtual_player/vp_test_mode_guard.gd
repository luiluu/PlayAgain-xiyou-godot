## T689：量数入口一律关测试模式。
##
## 为什么：本机开发用户目录（Kyo 的 user://modes/xiyou/）有 test_mode_unlock＋test_mode_state=1 时测试模式开着，
## 用过的技能直接升满、经验 ×10、掉落词缀加速。直接起 Godot 跑量数（不换 HOME）就会读到它，
## 同种子和干净环境约一半场次结果不同（T677 cc 核 P1）。
##
## 做法：把 XTestMode 的解锁／状态路径指到量数专用的空目录（那里没有解锁文件＝关），
## 不碰真实 user 目录里的两个文件；指完再读一次，还开着就打 VP_TEST_MODE_REFUSE、退出码 3 拒跑。
## 用法：入口 _ready 第一行 `if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "<入口名>"): return`；
## 子类先设开关再 super._ready() 的，由基类这一行管住。
extends RefCounted

const DIR := "user://test_vp_no_test_mode"
const EXIT_REFUSE := 3


## 返回 true＝已关、可以跑；false＝还开着，已请求退出（调用方要立刻 return）
static func ensure_off(node: Node, entry: String) -> bool:
	var real_on := XTestMode.enabled()
	XTestMode.unlock_override = DIR.path_join("test_mode_unlock")
	XTestMode.state_override = DIR.path_join("test_mode_state")
	XTestMode._on_loaded_from = "<unloaded>"
	var on := XTestMode.enabled()
	print("VP_TEST_MODE|entry=%s|real=%s|isolated=%s" % [entry, real_on, on])
	if on:
		push_error("VP_TEST_MODE_REFUSE|entry=%s|测试模式还开着（%s 里有解锁文件），量数作废、拒跑" % [entry, DIR])
		node.get_tree().quit(EXIT_REFUSE)
		return false
	return true

