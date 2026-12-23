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
		"fix":  # 稿里建议的补偿，只在内存里乘
			pass
		_:
			push_error("T867 不认识的模式 " + mode)
	XTianqiSkills.reload_table()
	if mode == "fix":
		apply_fix()
	print("T867_MODE|" + mode)


## 建议的补偿：招 → 倍数（乘在生效后的总系数上）。桐人每段 30%→50%、36%→58%、25%→38%、60%→96%；
## 宿傩 解／捌每段 3→3.3、领域斩 1→1.1；拳一 每段 96%→102%、真.认真一拳 3→3.2
const FIX := {9972: 50.0 / 30.0, 9973: 58.0 / 36.0, 9974: 38.0 / 25.0, 9977: 1.6, 10229: 1.1, 10230: 1.1, 10231: 1.1, 9938: 1.0625, 9939: 1.0625, 10615: 3.2 / 3.0}
static func apply_fix() -> void:
	var d := XTianqiSkills.data()
	if d.has("_t867_fix"):
		return
	d["_t867_fix"] = 1
	for id in FIX:
		var dm: Dictionary = d.skills[str(id)].damage
		dm["coef"] = float(dm.get("coef", 1.0)) * float(FIX[id])
		print("T867_FIX|%d|%s|%s" % [id, str(dm.stats), str(XTianqiSkills.spec(id).damage.coef)])
