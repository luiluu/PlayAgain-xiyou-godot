class_name XGearInfo
extends RefCounted
## 品质、实例词缀和套装说明共用已转换的规则数据。
const XNAMES := ["命中","闪避","暴击","暴击回避","魔法闪避","魔法反射","反击","生命再生","魔法再生","怒气再生"]
const SNAMES := ["受击概率","防御效果","回复效果","药品效果","魔法消耗","怒气充能","物理承伤","魔法承伤","地形承伤","经验获得"]
static func text(parent: Control, value: String, color := XUI.TEXT, size := 22) -> void:
	var label := XUI.label(value,size,color)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(label)
static func button_color(b: Button, item: Dictionary) -> void:
	b.add_theme_color_override("font_color",XGear.color(item))
	b.add_theme_color_override("font_hover_color",XGear.color(item))
	b.add_theme_color_override("font_focus_color",XGear.color(item))
static func details(parent: Control, item: Dictionary, a: XActor = null) -> void:
	text(parent,str(item.name),XGear.color(item),26)
	text(parent,"品质："+XGear.quality_name(item),XGear.color(item))
	text(parent,"强化插槽：%d / %d"%[int(item.get("upgradeSlots",6)),int(item.get("originalUpgradeSlots",6))],XUI.SYSTEM)
	var names := []
	for affix in item.get("affixIds",[]):
		var rec := XDB.rec(str(affix.table),int(affix.id))
		names.append(str(rec.get("meta",{}).get("prefixSuffixName",rec.get("name",""))))
	if not names.is_empty():text(parent,"词缀："+"、".join(names))
	if item.has("runewordName"):text(parent,"符文之语："+str(item.runewordName),XUI.SYSTEM)
	var req := int(item.get("meta",{}).get("req_level",0))
	if req>0:text(parent,"需求等级：%d"%req)
	var eff := XTianqiGear.effective_params(item)  # 期四装备八项（T104）：关着同 item.params
	for i in range(8):
		var value := XXiyouNumber.display_int(float(eff[i]))
		if value != 0.0:
			text(parent, "%s  %s%s" % [XMenu.PARAM_NAMES[i], "+" if value >= 0.0 else "", XXiyouNumber.integer(value)])
	for suit_id in item.get("equipment",{}).get("suits",[]):
		var suit := XDB.rec("EquipSuits",int(suit_id))
		if suit.is_empty():continue
		var suit_title := XTianqiCardFix.suit_name(int(suit_id), str(suit.name))  # T865：套装正式名（西游档原样）
		if XTianqiSuitFixed.is_fixed_suit(int(suit_id)):
			var fbs := XTianqiSuitFixed.fixed_bonuses(int(suit_id))
			if fbs.is_empty():
				continue
			text(parent,XTianqiSuitFixed.fixed_header(suit_title,int(suit_id)),XUI.SYSTEM)
			for bonus in fbs:
				var cd := XTianqiSuitFixed.combat_desc(int(suit_id))  # T717 R2（P3-2）：战斗类写实际效果
				text(parent,cd if cd!="" else bonus_text(bonus),XUI.POWER_UP if a!=null else XUI.TEXT,20)
			continue
		var count := int(XEquipSuits.counts(a).get(int(suit_id),0)) if a!=null else 0
		var sig_lines := XTianqiSuits.signature_gear_lines(int(suit_id))  # T778：2D 招牌套正式展示（西游档／关开关为空）
		if sig_lines.is_empty():
			sig_lines = XXmasRewards.suit_lines(int(suit_id))  # T800 圣诞老人套装：掉落效果不在套装表里，照招牌套写实际效果
		if not sig_lines.is_empty():
			var sig_name := str(sig_lines[0].get("name", suit_title))
			text(parent,"%s（已装备 %d 件）"%[sig_name,count] if a!=null else sig_name,XUI.SYSTEM)
			for row in sig_lines:
				text(parent,"%d 件：%s"%[int(row.req),str(row.text)],XUI.POWER_UP if count>=int(row.req) else XUI.DIM,20)
			continue
		text(parent,"%s（已装备 %d 件）"%[suit_title,count] if a!=null else suit_title,XUI.SYSTEM)
		for bonus in suit.bonuses:
			text(parent,"%d 件：%s"%[int(bonus.requirePieces),bonus_text(bonus)],XUI.POWER_UP if count>=int(bonus.requirePieces) else XUI.DIM,20)
	if not item.get("upgrades",[]).is_empty():
		text(parent,"已镶嵌："+"、".join(item.upgrades.map(func(u):return str(u.name))),XUI.DIM,20)
static func bonus_text(b: Dictionary) -> String:
	var parts := []
	for group in ["param","xparam","sparam","bResult"]:
		var labels: Array={"param":XMenu.PARAM_NAMES,"xparam":XNAMES,"sparam":SNAMES,"bResult":["队伍经验","队伍精魂","队伍掉率"]}[group]
		for i in range(labels.size()):
			var plus := float(b[group+"Plus"][i]);var rate := float(b[group+"Rate"][i])
			if plus!=0:parts.append("%s %s%s%s"%[labels[i],"+" if plus>0 else "",flat_bonus(plus) if group == "param" else number(plus),"" if group=="param" else "%"])
			if rate!=1:parts.append("%s ×%s"%[labels[i],number(rate)])
	for id in b.skills:
		var skill := XDB.rec("Skills",int(id))
		parts.append("获得 "+str(skill.get("name","技能%d"%int(id))))
	for id in b.states:
		parts.append("状态 "+str(XDB.rec("States",int(id)).get("name",id)))
	for id in b.statesResist:
		parts.append("免疫 "+str(XDB.rec("States",int(id)).get("name",id)))
	return "、".join(parts) if not parts.is_empty() else "无额外加成"

static func flat_bonus(value: float) -> String:
	var large := XXiyouNumber.large(value)
	return large if large != "" else number(value)


static func number(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value,float(roundi(value))) else str(value)
