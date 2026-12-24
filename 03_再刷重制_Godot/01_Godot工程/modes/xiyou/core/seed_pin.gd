extends RefCounted
## T864：存档种子（XState.orb_seed）的固定入口，只给测试用。测试公共启动（tests/test_main_loop.gd）把 base 设成非 0 后，
## 本进程里第 n 份新状态的种子由 base＋n 派生：同一场测试每次跑都一样，同一进程里两份新状态仍然不同。
## base＝0（正常游戏）时照旧现取随机；发行包（template）一律不认。不写 class_name：测试启动脚本要能单独载入它。

static var base := 0
static var _drawn := 0


static func pin(value: int) -> void:
	base = value
	_drawn = 0


## 固定时返回种子（0～2³²-1），没固定返回 -1。
static func next() -> int:
	if base == 0 or OS.has_feature("template"):
		return -1
	_drawn += 1
	var r := RandomNumberGenerator.new()
	r.seed = hash([base, _drawn])
	return r.randi()
