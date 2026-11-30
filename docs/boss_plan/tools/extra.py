import sim_boss as S, json, copy
R=300
out={}
def b(*a,**k): return S.batch(*a,runs=R,**k)
print('raw dmg/s'); 
for x in S.WAVES:
  for k in (1,5): print(x,k,b(x,'average',2,k)['raw'])
print('sensitivity avg duo k1>k5')
sens={}
for x in S.WAVES:
  for tag,kw in (('base',{}),('locked dmg only (no % floor)',dict(floor_on=False)),('dps x0.5',dict(dps_mul=.5)),('dps x2',dict(dps_mul=2)),('dps x5',dict(dps_mul=5)),('hit x0.75',dict(hit_mul=.75)),('hit x1.33',dict(hit_mul=1.33)),('no form noise',dict(noise=False))):
    r=[b(x,'average',2,k,**kw) for k in (1,5)]
    sens.setdefault(x,{})[tag]=[round(r[0]['win']*100),round(r[1]['win']*100),round(r[0]['len'] or 0)]
    print(x,tag,sens[x][tag],flush=True)
print('builds avg duo / expert'); blds={}
for x in S.WAVES:
  for nm in ('plan_warden','plan_arcanist','plan_vanguard','plan_banker','plan_leviathan','xplan_leviathan'):
    r=[b(x,nm,2,k) for k in (1,5)]
    blds.setdefault(x,{})[nm]=[round(r[0]['win']*100),round(r[1]['win']*100),round(r[0]['len'] or 0)]
    print(x,nm,blds[x][nm],r[1]['acts'],flush=True)
for x in S.WAVES:
  for nm in ('xplan_leviathan','xplan_arcanist'):
    r=b(x,nm,8,5); print(x,nm,8,r['win'],r['len'])
print('cuts (avg duo k1>k5): skip ability')
for x,sk in (('understudy',('wire',)),('understudy',('late',)),('listener',('click',)),('listener',('blackout',)),('foster',('supper',))):
  print(x,sk,[round(b(x,'average',2,k,skip=sk)['win']*100) for k in (1,5)])
print('nightmare')
for x in S.WAVES:
  k=copy.deepcopy(S.BOSS); q=k[x]; q['hp2']*=1.25; q['shield']*=1.25; q['dmg']['pct']=min(.85,q['dmg']['pct']*1.15); q['basic']['pct']*=1.25; q['add_dps']*=1.3
  for a in q['acts']: a['gap']*=.8
  print(x,[(a,[round(b(x,a,2,z,knobs=k)['win']*100) for z in (1,5)],round(b(x,a,2,5,knobs=k)['len'] or 0)) for a in ('average','expert')],flush=True)
json.dump(dict(sens=sens,builds=blds),open('extra.json','w'))
