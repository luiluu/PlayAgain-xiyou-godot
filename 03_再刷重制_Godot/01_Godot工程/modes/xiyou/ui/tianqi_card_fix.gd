class_name XTianqiCardFix
extends RefCounted
## 【cc·天启篇·未经审查】T865 装备说明卡对平（只改显示）。XHelpCard._content 末尾的装备视图、XGearInfo 的套装标题接这里；西游档原样返回。
## 一、「等级需求」一行按能不能穿实际读的 <req_level> 写（XActor.can_equip）；没有这条标签的写「无」。
## 二、套装名统一成游戏里的正式名：原版套装表的名字是制作时的代号（所有伤害板甲、两个都叫银狼），
##    套装给的被动技能（「套装:圣殿骑士(3)」）和多数卡面用的才是正式名。套装标题改用正式名，卡面写错的三件（高阶黑暗）改过来。
## 三、庇护灵纹之裤同时算庇护阵师的一件，卡上补一行。

## 套装号 → 正式名（出处：该套装被动技能名／成员卡面）
const SUIT_NAMES := {1: "斩首双刀", 15: "高阶寒冰", 16: "高阶大地", 17: "高阶雷电", 18: "高阶自然", 19: "高阶奥术", 20: "高阶神圣", 21: "高阶黑暗",
	23: "圣殿骑士", 26: "银鬃狼纹", 31: "亚特兰蒂斯士官", 38: "幻影精灵", 40: "庇护阵师", 64: "高阶庇护阵师", 73: "钳嘴巨龟", 82: "祭天法具",
	83: "铁将军下装", 93: "漫游枪手", 94: "骑兵元帅", 95: "暗夜杀手", 104: "庇护灵纹", 120: "菜鸟", 169: "黑耀魔能", 223: "快快长大"}
## 套装号 → 成员卡面要换的字样 [[原文, 换成]…]
const SUIT_LINES := {21: [["高阶神圣(3)(神圣伤害", "高阶黑暗(3)(黑暗伤害"]]}
## 防具原号 → 卡面补的行
const EXTRA_LINES := {2622: "\\c[3]套装:庇护阵师(4)(获得庇护阵法，所有人受到的所有伤害降低1000)"}

static var _req := RegEx.create_from_string("(<pos=AP\\w* text=(?:\\\\c\\[\\d+\\])?等级需求\\s*[:：]\\s*)(\\d+|无)")


static func on() -> bool:
	return XTianqiBase.TUNE_T865 and XTianqi.active(XState.current)


static func suit_name(id: int, fallback: String) -> String:
	return str(SUIT_NAMES.get(id, fallback)) if on() else fallback


## 没有要改的原样返回 obj，否则返回浅拷贝（只换 note）
static func gear_view(obj: Dictionary) -> Dictionary:
	if obj.is_empty() or not (obj.has("wtypeId") or obj.has("atypeId")) or not on():
		return obj
	var before := str(obj.get("note", ""))
	var need := int(obj.get("meta", {}).get("req_level", 0))
	var note := _req.sub(before, "${1}" + (str(need) if need > 0 else "无"), true)
	var eq = obj.get("equipment", {})
	for v in (eq.get("suits", []) if eq is Dictionary else []):
		for pr in SUIT_LINES.get(int(v), []):
			note = note.replace(pr[0], pr[1])
	if obj.has("atypeId"):
		var extra := str(EXTRA_LINES.get(int(obj.get("base", obj.get("id", 0))), ""))
		if extra != "" and not note.contains(extra):
			note += "\n<pos=APs text=%s size=18 color=rgba(255,255,255,1) line=false align=0>" % extra
	if note == before:
		return obj
	var o := obj.duplicate(false)
	o["note"] = note
	return o
