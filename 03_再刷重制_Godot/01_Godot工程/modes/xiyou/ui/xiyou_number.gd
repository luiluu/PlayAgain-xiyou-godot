class_name XXiyouNumber
extends RefCounted
## 数量型字段在显示层调用；百分比、等级与物品件数仍用各自的原格式。

const KEY := "codexScientificNumbers"
const THRESHOLD := 1e6
const SUPERSCRIPTS := "⁰¹²³⁴⁵⁶⁷⁸⁹"
const UNITS := ["", "万", "亿", "兆", "京", "垓", "秭", "穰", "沟", "涧", "正", "载"]


## 没有大数替代文本时返回空串，调用方继续用原有的小数位、逗号或中文缩写。
static func large(value: float, tianqi: bool = XTianqi.active(XState.current), keep_units := false) -> String:
	if tianqi:
		return ""
	if not is_finite(value):
		return str(value)
	var magnitude := absf(value)
	if magnitude < THRESHOLD:
		return ""
	if not XConfig.flag(KEY):
		if keep_units:
			return ""
		var unit := clampi(floori(log(magnitude) / log(10000.0)), 1, UNITS.size() - 1)
		# 对数可能把恰好等于单位的值估低一档。
		if unit + 1 < UNITS.size() and magnitude >= pow(10000.0, unit + 1):
			unit += 1
		var amount := String.num(value / pow(10000.0, unit), 2)
		return amount + UNITS[unit]
	var exponent := floori(log(magnitude) / log(10.0))
	var cents := roundi(magnitude / pow(10.0, exponent - 2))
	if cents >= 1000:
		cents = 100
		exponent += 1
	var raised := ""
	for digit in str(exponent):
		raised += SUPERSCRIPTS[int(digit)]
	@warning_ignore("integer_division")
	return "%s%d.%02d×10%s" % ["-" if value < 0.0 else "", cents / 100, cents % 100, raised]


## 飘字、统计等原有中文单位的显示可直接沿用自己的精度。
static func scientific_override(value: float) -> String:
	return large(value, XTianqi.active(XState.current), true)


static func integer(value: Variant) -> String:
	var text := large(float(value))
	return text if text != "" else str(value) if value is int else XMenu.int_text(float(value))


static func grouped(value: float, tianqi: bool = XTianqi.active(XState.current)) -> String:
	var text := large(value, tianqi)
	return text if text != "" else XMenu._group(value)


## 比较列仍取整数，但西游大数保留浮点范围，避免溢出成 64 位整数的下界。
static func display_int(value: float) -> float:
	if not XTianqi.active(XState.current) and (not is_finite(value) or absf(value) >= THRESHOLD):
		return value
	return float(int(value))


## 事件的替换只认积分变量，其他变量可能是楼层、等级或任务编号。
static func message_variable(state: XState, id: int) -> String:
	if state == null:
		return "0"
	var value = state.variable(id)
	if id == XState.ECO_SCORE_VAR:
		var text := large(float(value), XTianqi.active(state))
		if text != "":
			return text
	return str(int(value))
