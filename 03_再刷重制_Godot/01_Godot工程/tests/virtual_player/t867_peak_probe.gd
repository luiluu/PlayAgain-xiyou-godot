extends "res://tests/virtual_player/t687_peak_probe.gd"
## 【cc·T867】全角色峰值。口径、参数和 t687_peak_probe 逐字相同，只多一处：147 非天带上十场剑道争锋全胜学到的招和被动
## （同 t849_feitian_probe 的 --feitian=full，启封走得到的上限）。93 炭治郎分日呼、水呼两支，另用 t760_tanjiro_t687_probe 量。


func _lianyu_state(id: int) -> XState:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--fix="):  # 试补法：读表之后换一次
			load("res://tests/virtual_player/t867_modes.gd").apply_fix(x.substr(6))
	var s := super._lianyu_state(id)
	if id != 147:
		return s
	var a := s.actor(id)
	for sid in [10547, 10494, 10485, 10486, 10487, 10488, 10546, 10482, 10548]:
		a.learn_skill(sid)
	for v in range(1580, 1590):
		s.set_variable(v, 1)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return s


## 【cc·T870】--panel-only：不出招，只打印开战后的八项面板（T870_PANEL），给副属性折算表做实测对照
func _measure_lianyu(s: XState, a: XActor, tier: String) -> Dictionary:
	if not OS.get_cmdline_user_args().has("--panel-only"):
		return super._measure_lianyu(s, a, tier)
	var logic := _lianyu_battle(s, a, 20261117 + int(a.actor_id) + seed_off)
	print("T870_PANEL|%d|%s" % [int(a.actor_id), JSON.stringify(range(8).map(func(i): return roundi(a.param(i))))])
	logic.end_battle()
	return {}
