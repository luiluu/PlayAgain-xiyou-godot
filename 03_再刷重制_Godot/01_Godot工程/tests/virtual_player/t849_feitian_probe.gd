extends "res://tests/virtual_player/t527_trade_probe.gd"
## T849：非天剑道争锋招的量数。口径、养成、木桩全沿用 t527／t445 炼狱（--force-all-tiers 强制每招各量一遍），只在建档后把剑道争锋学到的招补上：
##   --feitian=wins  四场常规胜场（13／20／22／26 层）＋28 层：学 10481、10484、10547、10489，剑变量 1580／1582／1584／1586／1588 各 1（启封走得到的上限）
##   --feitian=one   再用掉「剑道争锋（胜）」：只剩 10485～10488、10547，剑变量同上
##   --feitian=full  one 再加三个融合被动 10546／10482／10548、十个剑变量全满（宝宝路线才有，启封走不到，只量上界）
## 不带 --feitian 与 t527 逐字相同。

var mode := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--feitian="):
			mode = a.substr(10)
	super._ready()


func _lianyu_state(id: int) -> XState:
	var s := super._lianyu_state(id)
	if id != 147 or mode == "":
		return s
	var a := s.actor(id)
	var ids := [10481, 10484, 10547, 10489, 10494] if mode == "wins" else [10547, 10494, 10485, 10486, 10487, 10488]
	if mode == "full":
		ids += [10546, 10482, 10548]
	for sid in ids:
		a.learn_skill(sid)
	for v in range(1580, 1590):
		if mode == "full" or v % 2 == 0:
			s.set_variable(v, 1)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return s
