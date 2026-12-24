extends RefCounted
## 【cc·T867】拆账：在本进程内存里把某一项退回 T826／T838 之前，代码默认值不动。每次只退一项，和 now 同种子配对比。
##   armor  防具元素伤 1%～3% 退回 5%～20%（D468）
##   weapon 止戈、斩风、钝锋三件和旧装武器元素 +30% 上限退回（D468、D469）
##   tune   十个人的收高退回（T838A／B）
##   jinran 关法宝浸染（1222a 新开的）
##   cap    九线合用旧顶装回来（T687 拆的）
## 「去掉再动」不走这里：在把 T826 整单退掉的工程副本里跑（--mode=act，见 T867_量数/建副本.py），开关凑不齐词条池、换伤和代码三样。
static func apply(mode: String) -> void:
	match mode:
		"armor":
			XTianqiGear.ARMOR_FINAL = false
		"weapon":
			XTianqiLedger.EQUIP_ELEM_CAP = false
			XTianqiBreaker.ZHANFENG_HALF_HIT = false
			XTianqiBreaker.DUNFENG_CRIT_CAP = false
			XTianqiQiyinEffects.ZHIGE_T838 = false
		"w_zhige":  # 收武器拆成单件
			XTianqiQiyinEffects.ZHIGE_T838 = false
		"w_zhanfeng":
			XTianqiBreaker.ZHANFENG_HALF_HIT = false
		"w_other":
			XTianqiLedger.EQUIP_ELEM_CAP = false
			XTianqiBreaker.DUNFENG_CRIT_CAP = false
		"tune":
			XTianqiBase.TUNE_T838A = false
			XTianqiBase.TUNE_T838B = false
		"jinran":
			XTianqiJinran.ENABLED = false
		"cap":  # 九线合用旧顶装回来（T687 拆的）
			XTianqiLedger.CAP_NINE = true
		"t870", "fox2":  # T871 改前；fox2＝再把金狐每回合两动还回去（T826 前的行动次数），量她原来的奶量
			XTianqiBase.TUNE_T871 = false
		"fix", "kirito2", "fist", "raven", "best":  # 试补法，见 SETS
			pass
		_:
			push_error("T867 不认识的模式 " + mode)
	XTianqiSkills.reload_table()
	if mode == "fox2":
		XTianqiSkills.data().actors["98"].erase("traits_remove")
	if SETS.has(mode):
		apply_fix(mode)
	print("T867_MODE|" + mode)



## 试补法，只在内存里换这几招生效后的 damage 字段：
##   fix  桐人系数 ×1.6 左右（攻敏一起加）  kirito2  桐人合计不变、敏捷那半全改吃物攻
##   fist 拳一每段 96%→100%  raven 渡鸦黑翼裁决每段魔攻 80%→120%
const SETS := {
	"fix": {9972: {"atk": 0.5, "agi": 0.5}, 9973: {"atk": 0.58, "agi": 0.58}, 9974: {"atk": 0.38, "agi": 0.38}, 9977: {"atk": 0.96, "agi": 0.96}},
	"kirito2": {9972: {"atk": 0.6}, 9973: {"atk": 0.72}, 9974: {"atk": 0.5}, 9977: {"atk": 1.2}},
	"fist": {9938: 1.0, 9939: 1.0},
	"raven": {10125: {"mat": 1.2, "mhp": 0.01}},
	"best": {9972: {"atk": 0.6}, 9973: {"atk": 0.72}, 9974: {"atk": 0.5}, 9977: {"atk": 1.2}, 9938: 1.0, 9939: 1.0, 10125: {"mat": 1.2, "mhp": 0.01}},
}
static func apply_fix(name := "fix") -> void:
	var d := XTianqiSkills.data()
	if d.has("_t867_fix"):
		return
	d["_t867_fix"] = 1
	for id in SETS[name]:
		var dm: Dictionary = d.skills[str(id)].damage
		var v = SETS[name][id]
		if v is Dictionary:
			dm["stats"] = v
		else:
			dm["coef"] = v
		print("T867_FIX|%d|%s" % [id, str(XTianqiSkills.spec(id).damage)])
