extends "res://tests/virtual_player/t1018_cast_trace.gd"
## 【cc·T1018】同 t1018_cast_trace，给默认台子没配全的人补齐：小明学唐门一整套、芙空选路线并穿专属、狗逍遥学万剑归二带啤酒、云裳穿天衣。--form= 芙空路线

const WEAR := preload("res://tests/virtual_player/t918_wear.gd")


func _build_state(tpl: String, diff: String, tinfo: Dictionary, f: int, lv: int, ln: String, bs: int) -> Dictionary:
	var built: Dictionary = super(tpl, diff, tinfo, f, lv, ln, bs)
	var s: XState = built.state
	var id := int(tinfo.field[0])
	var a := s.actor(id)
	if id == 99:
		for sid in [8071, 8004, 8014, 8024, 8034, 8044, 8054]:
			a.learn_skill(sid)
	elif id == 181:
		var form := "fukong_alien"
		for x in OS.get_cmdline_user_args():
			if x.begins_with("--form="):
				form = x.substr(7)
		if not WEAR.apply(s, 181, form, "relic"):
			push_error("T1018 芙空没配上")
	elif id == 1:
		a.learn_skill(4752)
		s.gain_item(915, 99)
	elif id == 174:
		s.gain_gear("armor", XYunshang.ROBE_FIRST, 1)
		XEquipment.change(s, a, a.equip_slots().find(4), s.gear[s.gear.size() - 1])
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return built
