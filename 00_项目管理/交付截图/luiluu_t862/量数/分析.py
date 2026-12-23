import json,glob,os,sys,statistics as S
D=os.path.dirname(os.path.abspath(__file__))
def load(n):
    R={}
    for f in sorted(glob.glob(os.path.join(D,'%s.[0-9]*.json'%n)),key=lambda x:int(x.split('.')[-2])):
        sd=int(f.split('.')[-2])
        for r in json.load(open(f))['rows']:
            L=r['lianyu']
            for p in L['cast_peaks']+[dict(x,F=1) for x in L['forced_main']]:
                R.setdefault((r['actor'],p['skill'],p['skill_name']),{}).setdefault(sd,0)
                d=R[(r['actor'],p['skill'],p['skill_name'])]; d[sd]=max(d[sd],p['peak']/0.4/1e4)
    return R
if __name__=='__main__':
    a,b=load(sys.argv[1]),load(sys.argv[2])
    for k in sorted(set(a)|set(b)):
        x,y=a.get(k,{}),b.get(k,{})
        mx=S.median(x.values()) if x else 0; my=S.median(y.values()) if y else 0
        print(k,'学 %.0f [%s]'%(mx,' '.join('%.0f'%v for v in x.values())),'没学 %.0f'%my,'比 %.2f'%(mx/my) if my else '')
