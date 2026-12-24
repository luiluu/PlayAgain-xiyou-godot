extends RefCounted
## T896 两个量数探针共用的分组：角色 → 组名 → {learn 学上, forget 忘掉, raw 按原版记录跑（改前对照）}。只在测试进程里改内存，不动正式表。
## 组名用英文（云端量数会去掉中文）；探针参数 --case=<角色>-<组名>。
## 2 绿司机：base 没进阶／hat_off 脱帽 3792／hat_on 戴帽 3793／hat_on_old 戴帽改前；104 天虎令：base 没领悟／no7520 领悟全但不含尺剑碎空／all 全部；
## 56 瑞普：base 医疗／war_no3 作战但不给三条作战被动／war 作战（照 CE1303；5496 切换键不给，免得自动战斗中途切走）；86 张三丰：base 没突破／land 陆地神仙。

const TIANHU := [7490, 7491, 7493, 7494, 7495, 7496, 7497, 7498, 7499, 7500, 7501, 7502]
const RUIPU := [5487, 5491, 5492, 5493, 5494]
const RUIPU_OUT := [2087, 2094, 2096, 2099, 5497]
const ARMS := {
	2: {"base": {}, "hat_off": {"learn": [3792]}, "hat_on": {"learn": [3793]}, "hat_on_old": {"learn": [3793], "raw": [3793]}},
	104: {"base": {}, "no7520": {"learn": TIANHU}, "all": {"learn": TIANHU + [7520]},
		"no7501": {"learn": TIANHU + [7520], "forget": [7501]}, "no7502": {"learn": TIANHU + [7520], "forget": [7502]}, "no_both": {"learn": TIANHU + [7520], "forget": [7501, 7502]}},
	56: {"base": {}, "war_no3": {"learn": RUIPU, "forget": RUIPU_OUT}, "war": {"learn": RUIPU + [5488, 5489, 5490], "forget": RUIPU_OUT}},
	161: {"skill": {"learn": [10070]}},
	86: {"base": {}, "land": {"learn": [5870], "forget": [5856]}},
}


static func pick() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			var p := a.substr(7).split("-", true, 1)
			assert(ARMS.get(int(p[0]), {}).has(p[1]), "没有这一组：" + a)
			return [int(p[0]), p[1]]
	return [0, ""]


static func teach(a: XActor) -> void:
	var c := pick()
	if int(a.actor_id) != int(c[0]):
		return
	var arm := str(c[1])
	var sp: Dictionary = ARMS.get(int(a.actor_id), {}).get(arm, {})
	for id in sp.get("raw", []):
		XTianqiSkills._skills.erase(id)  # has()／spec() 读的是这份整数键缓存
		XTianqiSkills._recs.clear()
	for id in sp.get("forget", []):
		a.forget_skill(id)
	for id in sp.get("learn", []):
		if not a.skill_ids.has(id) and not sp.get("forget", []).has(id):
			a.learn_skill(id)
	a.param_mark_dirty()
	a.refresh_passive()


## 机械臂把副手格改成武器格：照 T862，补上同一把
static func second_weapon(a: XActor) -> void:
	if int(a.actor_id) != 56 or not a.skill_ids.has(5487):
		return
	a.add_state(960)
	a.refresh_passive()
	var w: Dictionary = a.equips[0].duplicate(true)
	w["instanceId"] = "t896_dual"
	a.equips[1] = w
	a.param_mark_dirty()
	a.refresh_passive()
