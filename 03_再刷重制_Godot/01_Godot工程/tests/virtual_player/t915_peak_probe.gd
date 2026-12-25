extends "res://tests/virtual_player/t867_peak_probe.gd"
## 【cc·T915】轮回者·里德（183）单招峰值：口径、参数同 t867_peak_probe，只多——183 当开放、发剑、戴六道木剑；
## 强制量时轮回满 3 层（条件全中）。宿傩 172、五条悟 180 照 T867 原样。
## 用法：t915_peak_probe.tscn -- --tier=all --actors=172,180,183 --book-build=lianyu --noisy --seed=N --cap-nine=0 --force-all-tiers --raw-fallback --out=<json>


func _run() -> void:
	preload("res://tests/virtual_player/t915_boss_bench.gd").prepare()
	super._run()


func _weapon_for(a: XActor) -> String:
	return "sword" if int(a.actor_id) == XTianqiReid.ACTOR else super._weapon_for(a)


func _prime(logic, a, e, sk: Dictionary) -> void:
	super._prime(logic, a, e, sk)
	if XTianqiReid.own(a):
		XTianqiReid.data(a).layers = XTianqiReid.LAYER_MAX
