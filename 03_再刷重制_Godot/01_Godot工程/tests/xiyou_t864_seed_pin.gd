extends Node
## T864 固定存档种子入口（XState.SEED_PIN，测试公共启动 test_main_loop.gd 里打开）：
## 一、固定后第 n 份新状态的种子每次都一样，同一进程里相邻两份不同；
## 二、没固定（base＝0，正常游戏）时现取随机，重新固定不会影响它；
## 三、经公共启动跑的场景进来时已经固定（直接跑单个场景没有 -s，这条跳过）。

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _draw(n: int) -> Array:
	return range(n).map(func(_i): return XState.new().orb_seed)


func _run() -> void:
	var was: int = XState.SEED_PIN.base
	if OS.get_cmdline_args().has("res://tests/test_main_loop.gd"):
		_check("main_loop.pinned", was == 1222, was)
	XState.SEED_PIN.pin(77)
	var a := _draw(3)
	XState.SEED_PIN.pin(77)
	var b := _draw(3)
	_check("pinned.repeatable", a == b, [a, b])
	_check("pinned.distinct", a[0] != a[1] and a[1] != a[2], a)
	XState.SEED_PIN.pin(0)
	_check("unpinned.none", XState.SEED_PIN.next() == -1)
	var c := _draw(3)
	XState.SEED_PIN.pin(0)
	var d := _draw(3)
	_check("unpinned.random", c != d and c != a, [c, d])
	XState.SEED_PIN.pin(was)

	var failed := results.filter(func(r): return not r.passed)
	print("TEST_RESULT=" + JSON.stringify({"passed": results.size() - failed.size(), "total": results.size(), "failed": failed}))
	get_tree().quit(0 if failed.is_empty() else 1)
