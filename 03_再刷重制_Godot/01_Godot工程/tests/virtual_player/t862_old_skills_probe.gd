extends "res://tests/virtual_player/t527_trade_probe.gd"
## T862：剩下的老招改写复量。沿用 T527 口径（炼狱毕业装、36 层、单木桩、换伤支全选），建档后把各人的事件招学上。
## --t862-none＝不学（对照）；--t862-team＝再加全队能学到的（九条科技满级、萨麦尔格的祝福、天龙之力、欧皇／非酋之证），看全拿满有没有过头。
## 用法同 T850：--tier=all --actors=… --book-build=lianyu --noisy --seed=N --trade=all --force-all-tiers --act-tail --out=…

const LEARN := {
	1: [6214], 3: [4408], 7: [6215], 8: [3920], 9: [3920], 10: [3920], 11: [3920], 21: [229], 45: [5546], 56: [5487, 5492, 5493], 73: [6154],
	79: [2835, 4376, 4378, 4379, 4385, 4386, 4387, 4388], 82: [5546], 85: [7302, 7312], 88: [5892, 5909, 5914, 5920, 5923, 5925], 108: [5684], 142: [2747],
	148: [10532, 10529, 10533, 10534, 10535, 10536, 10537], 149: [10604, 10605, 10606, 10607, 10609, 10610, 10611, 10612]}
const DUAL_STATE := 960  # 机械臂开场挂的双持状态
const TEAM := [4564, 4575, 4586, 4597, 4608, 4619, 4630, 4641, 4652, 5560, 5565, 8101, 8102]


## 在成长（熟练度 80%）之前学上，跟别的招同一档熟练度
func _secrets(a: XActor) -> void:
	super._secrets(a)
	var args := OS.get_cmdline_user_args()
	if args.has("--t862-none"):
		return
	for sid in LEARN.get(int(a.actor_id), []) + (TEAM if args.has("--t862-team") else []):
		if not a.skill_ids.has(sid):
			a.learn_skill(sid)
	if int(a.actor_id) == 56:
		_second_weapon(a)


## 56 瑞普的机械臂把副手格改成武器格，原来的副手会被卸掉；照实际玩法补上第二把（同一把，按上限量）
func _second_weapon(a: XActor) -> void:
	a.add_state(DUAL_STATE)
	a.refresh_passive()
	if not a.is_dual_wield():
		push_error("T862 瑞普没进双持")
		return
	var w: Dictionary = a.equips[0].duplicate(true)
	w["instanceId"] = "t862_dual"
	a.equips[1] = w
