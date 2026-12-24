import json,collections
G='03_再刷重制_Godot/01_Godot工程/modes/xiyou/'
L=lambda n:{x['id']:x for x in json.load(open(G+'generated/db/'+n)) if x}
S=L('Skills.json');E=L('Enemies.json')
sp=json.load(open(G+'generated/db/CodexDamageElements.json'))['skills']
rs=json.load(open(G+'tianqi_data/skill_rework.json'))['skills']
P=G+'tianqi_data/damage_kinds.json'; K=json.load(open(P))
def orig(i): return sp.get(str(i),{}).get('mode') or {2:'magical'}.get(S[i]['hitType'],'physical')
MAG=set('恶魔印记 鲜血汲取 邪毒入体 恶魔之眼 沉默凝视 愤怒凝视 混乱凝视 极恶凝视 黑暗凝视 束缚术 地爆天星 归墟 归墟弹 老君符 魔化·老君符 流星火雨 封神榜 魔星降世 折磨 天道*裁决 天道*放逐 时间停滞 克拉辛的入梦曲 死亡梦魇 雷霆万钧 神之制裁 雷法·神雷咒【boss】必中 苦闷之环 虎王怒嚎 如来神掌 神圣新星 嘤嘤嘤 奇拉美之毒 巨浪术 电击器 饕餮魔功 摄人心魄'.split())
PHY=set('攻击 影杀 猴拳 灭世斩击 魔力居合斩 兽人散打·冲拳 回音重踏 爷拳'.split())
use=set(a['skillId'] for e in E.values() for a in e.get('actions',[]))
new={};skip=[]
for i,x in S.items():
    n=x['name'].strip()
    if x['damage']['type'] not in(1,2,5,6) or n not in MAG|PHY: continue
    t='magical' if n in MAG else 'physical'
    if orig(i)==t: continue
    if str(i) in rs and i!=309: skip.append((i,n,orig(i),t)); continue
    if i not in use and sp.get(str(i),{}).get('kind') not in('fixed','percent') and x.get('stypeId') in(1,) and False: continue
    why=('命中写物理、原表记魔法，按招的本意归物理' if x['hitType']==1 else '拳脚兵器招，同名统一归物理') if t=='physical' else ('命中写魔法、原表记物理，按招的本意归魔法' if x['hitType']==2 else '名字是术法，同名统一归魔法')
    new[str(i)]={'name':x['name'],'type':t,'why':why,'foe':True}
    if i not in use: skip.append((i,n,'不在敌人出招表，照同名改'))
K['skills']={**{k:v for k,v in K['skills'].items() if not v.get('foe')},**new}
K['_note']=K['_note'].split(' foe＝')[0]+' foe＝敌人招（同名统一：术法归魔法，拳脚、践踏、啃食、撕裂归物理）；抗性、承伤率都按 type 取，命中（能不能闪、能不能反射）照原表。'
json.dump(K,open(P,'w'),ensure_ascii=False,indent=1); open(P,'a').write('\n')
print(len(new)); print(skip); print(' '.join(k+v['name']+v['type'][0] for k,v in new.items()))
