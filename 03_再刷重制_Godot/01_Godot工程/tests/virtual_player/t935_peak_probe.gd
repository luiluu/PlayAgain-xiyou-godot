extends "res://tests/virtual_player/t867_peak_probe.gd"
## T935 单招峰值：口径同 T867，多 --tune=0（关 TUNE_T935，改前对照）


func _ready() -> void:
	XTianqiBase.TUNE_T935 = not OS.get_cmdline_user_args().has("--tune=0")
	XTianqiSkills.reload_table()
	super._ready()
