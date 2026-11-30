import json,sys,statistics as st
d=json.load(open(sys.argv[1] if len(sys.argv)>1 else 'probe_base.json'))
W=[9,10,11,19,20,21,24,25]
T=d['teams']
def bossdps(b):
    g=sum(p['gun'] for p in b['per'])*(1+b['rate']); pet=sum(p['pet'] for p in b['per'])
    return (g+pet)*(1+b['hex'])
ids=[]
for t in T:
    if (t['id'],t['n']) not in ids: ids.append((t['id'],t['n']))
print('targets',[round(r['target'],1) for r in T[0]['rows'] if r['w'] in W])
for k in ids:
    ts=[t for t in T if (t['id'],t['n'])==k]
    s=[]
    for w in W: s.append(round(st.mean(t['rows'][w-1]['strain'] for t in ts)))
    b=[];te=[]
    for w in (10,20,25):
        b.append(round(st.mean(bossdps(t['rows'][w-1]['boss']) for t in ts))); te.append(round(st.mean(t['rows'][w-1]['boss']['tempest'] for t in ts)*100,2))
    c=[round(st.mean(t['rows'][w-1]['dps'] for t in ts)) for w in (10,20,25)]
    print(k,'strain',s,'bossdps',b,'crowd',c,'temp%/s',te, ts[0]['rows'][24]['load'][0][:60])
for s in (1,2,3):
  for w in (10,20,25): print(s,w,[ (r['mods'],r['n'],r['eff'],round(r['d'],2)) for r in d['waves']['%d_2'%s] if r['w']==w])
