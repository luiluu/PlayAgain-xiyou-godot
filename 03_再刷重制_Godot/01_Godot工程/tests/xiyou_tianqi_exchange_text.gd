extends Node
## T1024 守门：启封里每件带兑换价的道具，卡上写的需求数、头颅／道具名、货币名要跟备注里实收的那一条一致。
## 实收＝<item N Buy Price: k>（收 k 个道具 N）或 <Variable 206 Buy Price: k>（收 k 肝帝积分）。
## 只认「N……兑换」这种写法；「60级消耗65个」之类是用掉多少，不是兑换价。
const Kit := preload("res://tests/lib/tq_save_kit.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var kit := Kit.new("xiyou_tianqi_exchange_text")
	XState.current = Kit.new_game()
	var price_rx := RegEx.create_from_string("(?i)<(item|variable) (\\d+) Buy Price: (\\d+)>")
	var said_rx := RegEx.create_from_string("(\\d+)\\s*(?:[个张颗枚份本]|(?=肝帝积分))([^\\n<>。，\\d]{0,24}?)兑换")
	var checked := 0
	var bad := []
	for db in ["Items", "Weapons", "Armors", "Skills"]:
		for i in range(1, XDB.table(db).size()):
			if XDB.table(db)[i] == null:
				continue
			var r := XDB.rec(db, i)
			var note := str(r.get("note", ""))
			var prices := price_rx.search_all(note)
			if prices.is_empty():
				continue
			for m in said_rx.search_all(str(r.get("description", "")) + "\n" + note):
				checked += 1
				var ok := false
				for p in prices:
					var want := "肝帝积分"
					if p.get_string(1).to_lower() == "item":
						want = str(XDB.rec("Items", int(p.get_string(2))).get("name", ""))
					elif p.get_string(2) != "206":
						continue
					ok = ok or (m.get_string(1) == p.get_string(3) and _core(m.get_string(2)) == _core(want))
				if not ok:
					bad.append("%s:%d %s 写「%s」实收 %s" % [db, i, r.get("name", ""), m.get_string(), ", ".join(prices.map(func(p): return p.get_string()))])
	for b in bad:
		print("FAIL ", b)
	var passed := bad.is_empty() and checked >= 100
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1 if passed else 0, "total": 1, "count": checked}))
	get_tree().quit.call_deferred(0 if passed else 1)


static func _core(s: String) -> String:
	for w in ["头颅", "：", ":", "的", " ", "不朽"]:  # 「不朽魂灯」是道具「魂灯」带品质叫法，号角卡一直这么写
		s = s.replace(w, "")
	return s
