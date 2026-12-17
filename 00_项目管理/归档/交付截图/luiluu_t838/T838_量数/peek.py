import json,glob,sys
for f in sorted(glob.glob(sys.argv[1])):
  for r in json.load(open(f))['rows']:
    if 'peak' in r:
      print(f.split('/')[-1],r['actor'],r.get('battle_tier'),r.get('skill'),r.get('skill_name'),round(r['peak']/4e3,1),round(r.get('peak_base',r['peak'])/4e3,1))
    else: print(f.split('/')[-1],r.get('actor'),'NO PEAK',{k:v for k,v in r.items() if k in('skip','reason','k_skip')})
