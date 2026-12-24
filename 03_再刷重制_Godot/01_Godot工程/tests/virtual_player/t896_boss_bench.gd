extends "res://tests/virtual_player/t867_boss_bench.gd"
## T896：首领实战 12 回合，本人和全队各打多少。台子、队友、逐角色记伤害都是 T867 那份，角色和组用 --case=<角色>-<组名>。
## --case=86-land --floors=28 --seeds=1-3 --max-turns=12 --out=…

const Arms := preload("res://tests/virtual_player/t896_arms.gd")


func _run() -> void:
	actors_arg = [Arms.pick()[0]]
	mode = "now"
	super._run()


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	Arms.teach(a)
	var out: Array = super(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)
	Arms.second_weapon(a)
	return out
