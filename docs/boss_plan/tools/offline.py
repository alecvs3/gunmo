"""Strain the extended model would read on the three boss waves (focus DPS on H, pace-adjusted raw)."""
import json,statistics as st
d=json.load(open('probe_nododge.json'))
REF=[9800,670,73,73,245]; WT=[1,1,.8,1,.7]
sc=lambda r,i:10*(max(r,0)/REF[i])**.7
hps={'foster':[5400,9000,12330,18000,22500,27000,31500,36000]}
K=json.load(open('boss_knobs.json'))
W={'foster':10,'listener':20,'understudy':25}; U=.35; L={'foster':88,'listener':140,'understudy':210}
# nominal landed damage per second on the team, unarmoured, average duo first attempt (sim_boss raw), melee / ranged
LAND={'foster':(4.67,1.68),'listener':(7.9,1.6),'understudy':(12.6,3.6)}
FILL={'foster':(700,4,2.2,0,.9),'listener':(1600,3,6,40,20),'understudy':(2500,4,8,60,40)} # H,M,P,R,S raw of 12 filler (about a wave 10/20/25 average body)
def boss(b,n):
    hp=K[b]['hp2']*K['global']['hp_scale'][b][n-1]
    f=FILL[b]
    H=hp*60/(L[b]*U)+f[0]
    # exposure scales with n
    M=LAND[b][0]*n/2*L[b]/60/.02+f[1]*20
    R=LAND[b][1]*n/2*L[b]/60/.18+f[3]/4
    P=f[2]+min(32,8+3*n)*1.6*.5
    S=f[4]+min(32,8+3*n)*K[b]['add_hp']/10.
    return [sc(x,i) for i,x in enumerate((H,M,P,R,S))]
def focus(bx): return (sum(p['gun'] for p in bx['per'])*(1+bx['rate'])+sum(p['pet'] for p in bx['per']))*(1+bx['hex'])
out={}
for b,w in W.items():
  for id,n in (('novice',1),('novice',2),('novice',4),('average',1),('average_ref',2),('average',3),('average',4),('average',8),('expert',1),('expert',2),('expert',4),('mixed',4)):
    ts=[t for t in d['teams'] if t['id']==id and t['n']==n]
    v=[];o=[]
    for t in ts:
        r=t['rows'][w-1]; ws=boss(b,n); tm=list(r['ax']); tm[0]=sc(focus(r['boss'])*60,0)
        sq=[WT[i]*ws[i]**2 for i in range(5)]; T=sum(sq)
        v.append(10*sum(sq[i]/T*(ws[i]-tm[i]) for i in range(5))); o.append(r['strain'])
    out['%s_%s_%d'%(b,id,n)]=[round(st.mean(o)),round(st.mean(v))]
    print(b,id,n,'today',round(st.mean(o)),'new',round(st.mean(v)),'diff',round(10*(sum(WT[i]*ws[i]**2 for i in range(5))/4.5)**.5),[round(x,1) for x in ws],[round(x,1) for x in tm])
json.dump(out,open('offline.json','w'))
