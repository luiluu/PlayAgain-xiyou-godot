exec(open('04_验证/本地结果/t899/scan.py').read())
T=R['skills']
def cel(i,dep=0):
    o=[]
    for c in CE.get(i,{}).get('list',[]):
        k,p=c['code'],c['parameters']
        if k==313: o.append(f"队员{p[0]}/{p[1]} {'挂' if p[2]==0 else '去'}{p[3]}{ST.get(str(p[3]),{}).get('name','')}")
        elif k==333: o.append(f"敌{p[0]} {'挂' if p[1]==0 else '去'}{p[2]}{ST.get(str(p[2]),{}).get('name','')}")
        elif k in(311,312,326,331,332,342,317,339): o.append(f"{k}{p}")
        elif k==122: o.append(f"变量{p}")
        elif k==121: o.append(f"开关{p}")
        elif k==111: o.append(f"若{p}")
        elif k==411: o.append('否则')
        elif k==412: o.append('完')
        elif k in(355,655): o.append('js:'+str(p[0]).strip())
        elif k==117: o.append(f"→CE{p[0]}")
    return o
