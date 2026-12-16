extends "res://tests/virtual_player/t675_runeword_matrix_probe.gd"
## 【cc·T687】T675 符文之语矩阵探针＋试验开关 --cap-nine=0|1（进程内设 XTianqiLedger.CAP_NINE，代码默认值不动）。
## 量 2K 两个未过 8% 的人（105 三哥、158 炮姐）拆旧顶后的新数。不是专项；用法同 t675_runeword_matrix_probe，多一个 --cap-nine。


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cap-nine="):
			XTianqiLedger.CAP_NINE = int(a.substr(11)) != 0
	print("T687_RW|cap_nine=%s" % str(XTianqiLedger.CAP_NINE))
	super._ready()
