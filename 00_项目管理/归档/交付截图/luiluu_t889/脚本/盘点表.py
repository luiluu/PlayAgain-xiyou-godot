import json,collections
G='03_再刷重制_Godot/01_Godot工程/modes/xiyou/'
L=lambda n:{x['id']:x for x in json.load(open(G+'generated/db/'+n)) if x}
S=L('Skills.json');A=L('Actors.json');E=L('Enemies.json')
sp=json.load(open(G+'generated/db/CodexDamageElements.json'))['skills']
rs=json.load(open(G+'tianqi_data/skill_rework.json'))['skills']; K=json.load(open(G+'tianqi_data/damage_kinds.json'))
use=collections.defaultdict(set)
for e in E.values():
    for a in e.get('actions',[]): use[a['skillId']].add(e['id'])
def hp(i): return (rs.get(str(i),{}).get('dmg_type') or S[i]['damage']['type']) in (1,2,5,6)
def who(i): 
    a=rs.get(str(i),{}).get('actor'); return A[a]['name'] if a in A else '通用' if str(i) in rs else '敌招'
def ty(i):
    r=K['skills'].get(str(i)); return {'physical':'物理','magical':'魔法','mixed':'混合','true':'真实'}[r['type'] if r else sp.get(str(i),{}).get('mode',{2:'magical'}.get(S[i]['hitType'],'physical'))]
mine=[int(k) for k in rs if int(k) in S and rs[k].get('damage')]
o=[]; w=o.append
w('# T889 结算盘点：不按「物理、魔法、真实」走的伤害\n')
w('依据 D508、D511。「改前」＝1223c；「改后」＝`XTianqiResist.KINDS` 打开。元素抗性、暴击、增伤的规则这次都没动。\n')
w('## 一、按机制\n')
w('| 种类 | 改前过物抗／魔抗 | 过元素抗性 | 暴击 | 承伤率 | 归类 | 改后 |\n| --- | --- | --- | --- | --- | --- | --- |')
mix=[i for i in mine if sp.get(str(i),{}).get('mode')=='mixed' and hp(i)]; fx=[i for i in mine if sp.get(str(i),{}).get('kind') in('fixed','percent') and hp(i)]
ef=[i for i in use if i in S and S[i]['damage']['type'] in(1,2,5,6) and sp.get(str(i),{}).get('kind') in('fixed','percent')]
sure=[i for i in mine if hp(i) and (rs[str(i)].get('hit_type',S[i]['hitType']))==0]; es=[i for i in use if i in S and S[i]['hitType']==0 and S[i]['damage']['type'] in(1,2,5,6)]
keep=[int(k) for k in K['keep']]
rows=[('我方混合招 %d 个'%len(mix),'拆两份各过各的','过','吃','按命中类型','物理＋魔法','不变，照新公式'),
('我方固定数招 %d 个（卡面早已改成吃属性，标签没跟上）'%len(fx),'**不过**','过','吃','按命中类型','逐招见第二节','过抗性'),
('敌人固定数招 %d 个'%(len(ef)-len(keep)),'**不过**','过','吃','按命中类型','按原表物理／魔法','过抗性；打本层标准抗性的人不变'),
('首领按生命百分比扣血 %d 个'%len(keep),'不过','过','吃','按命中类型','先不归（要一起定）','不变'),
('我方必中招 %d 个'%len(sure),'过','过','吃','**不看**','按原表／卡面','按归的类型取'),
('敌人必中招 %d 个（含上面固定数的）'%len(es),'过','过','吃','取物、魔里减得少的（T534）','按原表','按归的类型取'),
('持续伤害·按面板：毒奶、骨毒、亲母缠绕、火痕','**不过**','过','不吃','不看','毒奶魔法，其余物理','过一次抗性'),
('叠毒、出血（雄的怒吼 894、混乱剑气 550、死亡之眼、蛇毒、紫毒、鬼气等，返工补）','**不过**','不过','不吃','不看','吃物攻多的物理，其余魔法','过一次抗性；敌人打我方找平'),
('附骨之疽 224、260，吞云，雷鸣／狂风符文手套（返工补）','**不过**','不过','不吃','不看','魔法','同上'),
('轮回困难 1460、1461：每段附加一份攻击和一份魔攻（返工补）','**不过**','不过','不吃','不看','攻击那份物理，魔攻那份魔法','各过一次抗性；敌人打我方找平'),
('万古青天一株莲 7303 的伤害段（按治疗量算，返工补）','**不过**','过','不吃','不看','魔法','过一次抗性'),
('净化之雷 857、858、4013 固定扣 3000；神之制裁 8081、圣之制裁 8084、诀别世间 7319 动作里写死的扣血（返工补）','**不过**','不过','不吃','不看','8084 物理，其余魔法','同叠毒'),
('五条悟试炼里宿傩的斩击 10657（返工补）','只过标准那份','不过','不吃','不看','物理','抗性涨跌也算进去'),
('持续伤害·霸道真气','不过','过（无属性）','不吃','不看','**真实**','不变'),
('持续伤害·按持有者生命百分比（原版一批）','不过','过','不吃','不看','机制，不归','不变'),
('灼烧、寄生、冻伤等元素跳伤','从实扣折，已减过','跳伤本身不再过','主伤吃过','主伤看过','魔法（只标）','不变'),
('空蚀','从实扣折','不过','同上','同上','魔法（只标）','不变'),
('宝珠焚雷、影猎附伤','从实扣折','过附伤那一系','不吃','不看','魔法（只标）','不变'),
('器灵·随击、碎痕、残光','**不过**','过','不吃','不看','看主攻是物攻还是魔攻','过一次抗性'),
('器灵·溢噬、益势','从溢出折','过','不吃','不看','同上（只标）','不变'),
('白印·疫','**不过**','不过','真印可暴','不看','物理','过一次抗性'),
('殉印·判决（攻击时、被打时）','**不过**','不过','不吃','不看','物理','过一次抗性'),
('震印·落星、击倒溢出','从实扣折','落星过','不吃','不看','看主攻（只标）','不变'),
('灰镰处决','不过','不过','不吃','不看','真实（扣光剩余生命，只对普通敌人）','不变'),
('穿云弩附伤（按护盾）','**不过**','不过','不吃','不看','看主攻','过一次抗性'),
('飞蝗暗镖、轰雷溅射、武器溅射','从实扣折','不过','主伤吃过','主伤看过','随主招（只标）','不变'),
('铁壁反击、连珠弩（按普攻比例）','过','过','吃','看','物理','不变'),
('反弹、反伤（千倍反伤、仁王、镜伤等）','从所受伤害折','不过','不吃','不看','物理（只标）','不变'),
('人族毒鸡汤、残响','从实扣折','不过','不吃','不看','随主招（只标）','不变'),
('异化腐蚀、四骑士战火和疫病、烟火师轰炸、疫囊者毒','按生命百分比','不过','不吃','不看','首领机制，先不归','不变'),
('四骑士出招','过','过','按招','按档位承伤','按招写的物理／魔法','照新公式')]
for r in rows: w('| '+' | '.join(r)+' |')
w('\n追加行动、连放、反击、弱者词条追击都是再放一次技能，走正式结算，跟主招同样归类，没有单列。\n')
w('## 二、我方固定数招（逐招）\n\n| 招 | 角色 | 归类 | 卡面公式 |\n| --- | --- | --- | --- |')
for i in fx: w('| %d %s | %s | %s | %s ×%s |'%(i,S[i]['name'],who(i),ty(i),json.dumps(rs[str(i)]['damage'].get('stats',{'atk':1})),rs[str(i)]['damage'].get('coef')))
w('\n## 三、跟原表不一样的归类（我方 %d 招）\n\n| 招 | 角色 | 归类 | 为什么 |\n| --- | --- | --- | --- |'%len([1 for r in K['skills'].values() if not r.get('foe')]))
for k,r in [x for x in K['skills'].items() if not x[1].get('foe')]: w('| %s %s | %s | %s | %s |'%(k,r['name'],who(int(k)),ty(int(k)),r['why']))
w('\n真实伤害的招只有 2602 一个；机制里是霸道真气、灰镰处决。\n')
w('## 四、按协调定的归类改过的敌人招\n')
w('只有一个类型，抗性、承伤率、说明都读它；命中（能不能闪、能不能反射）照原表。同名统一：术法归魔法，拳脚、践踏、啃食、撕裂、兵器归物理。另有 1 攻击、367 冲拳、1915／1916 猴拳、4192 灭世斩击原表就记物理，这次把承伤率也从魔法改成物理。变动幅度见 T889 交付单。\n')
foe=[(int(k),r) for k,r in K['skills'].items() if r.get('foe')]
for t,n in(('physical','归物理'),('magical','归魔法')): w('- %s：'%n+'、'.join('%d %s'%(k,r['name']) for k,r in foe if r['type']==t)+'。')
w('\n还拿不准、先放着的：王之霸气（606、4057、4132）和霸气 3963 归物理（同名另两招吃物攻）；圣之制裁 8084、圣裁之雷、冥界之雷、无悲咒、邪咒炎冲这些名字像术法、但原招吃物攻的，照原表物理；309 魔力居合斩敌我共用，敌人那份归物理，我方装备改写的那份吃魔攻、照魔法。')
w('\n## 五、首领按生命百分比扣我方血（只列，不改）\n\n| 招 | 公式 | 用它的敌人数 | 现在 |\n| --- | --- | --- | --- |')
for i in sorted(use):
    if i in S and S[i]['damage']['type'] in(1,5):
        f=S[i]['damage']['formula']
        if ('b.hp' in f or 'b.mhp' in f) and '?' not in f: w('| %d %s | `%s` | %d | %s |'%(i,S[i]['name'],f.replace('\n',' ').replace('|','/')[:70],len(use[i]),'不过抗性' if i in keep else '整招过抗性'))
w('\n除此以外走机制的：四骑士战火、疫病、吞食，烟火师终焉轰炸（每人生命上限 5%），疫囊者毒，异化腐蚀（2%）。')
w('\n## 六、混合招名单（%d 个）\n'%len(mix)); w('、'.join('%d %s（%s）'%(i,S[i]['name'],who(i)) for i in mix)+'。')
w('\n## 七、敌人固定数招名单（%d 个）\n'%(len(ef)-len(keep))); 
for t in('物理','魔法'): w('- %s：'%t+'、'.join('%d %s'%(i,S[i]['name']) for i in sorted(ef) if i not in keep and ty(i)==t)+'。')
REG=json.load(open('03_再刷重制_Godot/03_转换工具/启封扣血登记.json'))['sites']
w('\n## 八、代码里所有会让生命变少的地方（%d 个函数，从登记表出）\n'%len(REG))
w('这一节不是手写的：天启篇数据校验会从代码里把扣血的写法全找出来，和登记表 `03_再刷重制_Godot/03_转换工具/启封扣血登记.json` 比，多一处、少一处、归「按面板」却没过抗性都报。\n')
w('| 归类 | 函数数 | 在哪 |\n| --- | --- | --- |')
by=collections.defaultdict(list)
for k,v in REG.items(): by[v['kind']].append(k.split('/')[-1].replace('.gd::','.'))
for k in('按面板','从实扣折','按生命比例','自付代价','正式结算','公共出口','不是伤害','只在西游档'):
    if by[k]: w('| %s | %d | %s |'%(k,len(by[k]),'、'.join('`%s`'%x for x in by[k])))
w('\n按面板的键（`damage_kinds.json` 的 mechs，from＝stat）：'+'、'.join('%s %s（%s）'%(k,v['name'],{'physical':'物理','magical':'魔法','main':'看主攻'}.get(v['type'],v['type'])) for k,v in K['mechs'].items() if v['from']=='stat')+'。')
open('00_项目管理/归档/交付截图/luiluu_t889/盘点表.md','w').write('\n'.join(o)+'\n'); print(len(mix),len(fx),len(ef),len(sure),len(es))
