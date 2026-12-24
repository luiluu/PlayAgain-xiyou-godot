extends "res://tests/virtual_player/t527_trade_probe.gd"
## T896：单招峰值，口径同 T862（炼狱毕业装、36 层、单木桩、换伤支全选），角色和组用 --case=<角色>-<组名>（见 t896_arms.gd）。
## --tier=all --case=2-hat_on --book-build=lianyu --noisy --seed=N --trade=all --force-all-tiers --act-tail --out=…

const Arms := preload("res://tests/virtual_player/t896_arms.gd")


func _run() -> void:
	only = [Arms.pick()[0]]
	super._run()


func _secrets(a: XActor) -> void:
	super._secrets(a)
	Arms.teach(a)
	Arms.second_weapon(a)
