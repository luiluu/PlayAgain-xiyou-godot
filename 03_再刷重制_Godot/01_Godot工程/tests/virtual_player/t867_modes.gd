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
		"tune":
			XTianqiBase.TUNE_T838A = false
			XTianqiBase.TUNE_T838B = false
		"jinran":
			XTianqiJinran.ENABLED = false
		"cap":  # 九线合用旧顶装回来（T687 拆的）
			XTianqiLedger.CAP_NINE = true
		_:
			push_error("T867 不认识的模式 " + mode)
	XTianqiSkills.reload_table()
	print("T867_MODE|" + mode)
