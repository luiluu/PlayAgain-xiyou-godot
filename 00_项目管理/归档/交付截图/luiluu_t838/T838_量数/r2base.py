import json,glob,re,os
H='../../luiluu_t687/T687_量数'
def load(fs):
    o={}
    for g in sorted(fs):
        s=int(re.search(r'(?:^|_)s(\d+)',os.path.basename(g)).group(1))
        for r in json.load(open(g, encoding="utf-8"))['rows']:
            if 'peak' in r: o.setdefault(r['actor'],{})[s]=r
    return o
old=load(glob.glob(H+'/峰值/cap0_s*_*.json')+glob.glob(H+'/峰值/补*cap0*.json'))
mat=load(glob.glob(H+'/法系武器_r2/s*_*.json'))
st=load(glob.glob(H+'/法杖180_r2/s*.json'))
def base(a):
    if a==153: return mat[a]
    if a==180: return st[a]
    return old[a]
