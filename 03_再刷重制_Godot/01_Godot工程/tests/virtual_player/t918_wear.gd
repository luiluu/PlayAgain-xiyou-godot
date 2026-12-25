extends RefCounted
## 【cc·T918】量数用：把被量的人换到某个形态、专属栏换成某一种。
##   form：fukong_base／fukong_red／fukong_alien／miemiezi_base／miemiezi_king
##   arm：relic＝本命专属法宝（带入队浸染的词条，99 级）、plain＝同上但去掉浸染词条、generic＝量数脚本原来发的通用法宝、none＝空着

const L := preload("res://modes/xiyou/core/tianqi_fukong_relic.gd")
const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
const FORMS := {181: ["fukong_base", "fukong_red", "fukong_alien"], 182: ["miemiezi_base", "miemiezi_king"]}
const LEVEL := 99.0


static func apply(s: XState, id: int, form: String, arm: String) -> bool:
	var a := s.actor(id)
	var slot := a.equip_slots().find(13)
	if id == 181:
		XTianqiFukong.test_free_route = true  # T920 选路锁死后，测试反复切路线的口子
		XTianqiFukong.set_fukong_route(a, form.trim_prefix("fukong_"))
	else:
		XTianqiFukong.set_miemiezi_king(a, form == "miemiezi_king")
	if arm == "none":
		a.equips[slot] = null
	elif arm != "generic":
		a.equips[slot] = null
		J.ensure_bound(s, id, true)
		var it = J.bound_item(s, id)
		if it == null:
			push_error("T918 没绑上：%d" % id)
			return false
		it.level = LEVEL
		if id == 181:
			L.set_form(it, form.trim_prefix("fukong_"))
		else:
			L.sync_skull(s)
		if arm == "plain":
			it.erase(J.FIELD)
		if not a.equips.any(func(e): return is_same(e, it)):
			push_error("T918 没穿上：%d" % id)
			return false
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return true
