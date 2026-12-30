extends RefCounted
## 参照（原版导出、旧版快照）里的字换成现在的说法，再逐字比。T1001 改过说法的句子用；规则写在各专项里，写窄一点，数字用 $1 原样带过去。
## 用法：const RW := preload("res://tests/lib/reword.gd")；RW.fwd(参照里读出的值, [["^当前没有制作订单$", "暂无制作订单"], …])


## 递归：字符串逐条套规则（正则，全部命中都换），键与数字不动
static func fwd(v, rules: Array):
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = fwd(v[k], rules)
		return out
	if v is Array:
		return v.map(func(x): return fwd(x, rules))
	if v is String:
		for r in rules:
			v = RegEx.create_from_string(r[0]).sub(v, r[1], true)
	return v
