extends "res://tests/virtual_player/t867_boss_bench.gd"
## T935 首领实战：台子同 T867，多 --tune=0（关 TUNE_T935，改前对照）、--robe（174 云裳穿山河作骨，固定打法：天衣没醒就敕衣点神唤醒自己，醒着就放山河击，把蓄势用足，量它占多少）。
## --tune=1 --actors=171 --floors=28 --seeds=1-10 --max-turns=12 --out=…


func _ready() -> void:
	XTianqiBase.TUNE_T935 = not OS.get_cmdline_user_args().has("--tune=0")
	XTianqiSkills.reload_table()
	if OS.get_cmdline_user_args().has("--robe"):
		Bench.force = _robe_play
	super._ready()


static func _robe_play(lg, u: XActor, skill, target) -> Array:
	var wake := XDB.rec("Skills", XYunshang.WAKE)
	if not XYunshang.awake(u) and u.skill_ids.has(XYunshang.WAKE) and lg.can_use(u, wake):
		return [wake, u]
	var hit := XDB.rec("Skills", XYunshang.MOUNTAIN)
	if lg.can_use(u, hit) and not lg.alive(lg.enemies).is_empty():
		if OS.get_cmdline_user_args().has("--diag"):
			print("T935_BANK|t%d|%.3f" % [lg.turn, float(XYunshang.data(u).bank) / (u.mhp * XYunshang.BANK_CAP)])
		return [hit, lg.alive(lg.enemies)[0]]
	return [skill, target]


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	var out: Array = super(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)
	if OS.get_cmdline_user_args().has("--robe") and int(a.actor_id) == XYunshang.ACTOR:
		s.gain_gear("armor", XYunshang.ROBE_FIRST, 1)
		XEquipment.change(s, a, a.equip_slots().find(4), s.gear[s.gear.size() - 1])
		a.refresh_passive()
		print("T935_ROBE|key=%d|slot=%d" % [XYunshang.key(a), a.equip_slots().find(4)])
	return out
