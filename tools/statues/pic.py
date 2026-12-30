import os,sys,pickle; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from look import *; import numpy as np
which=sys.argv[1]; S=pickle.load(open(WORK+'/%s_all.pkl'%which,'rb')); clear(); m=clay()
import plinth; S=plinth.stand(which,S)[0]
V=[S['body'][0]]
def put(n,v,f,sub=0,smooth=True):
    o=mesh(n,v,f,smooth); o.data.materials.append(m); V.append(np.asarray(v))
    if sub: q=o.modifiers.new('s','SUBSURF'); q.levels=q.render_levels=sub
put('body',*S['body'],1)
for n,v,f in S['soft']: put(n,v,f,1 if n not in('buckle','buckle2') else 0)
for v,f in S['hard']:
    o=mesh('h',v,f); o.data.materials.append(m); o.data.shade_smooth_by_angle if 0 else None; q=o.modifiers.new('e','EDGE_SPLIT'); q.split_angle=0.7
A=np.concatenate(V); lo=0; c=(A.min(0)+A.max(0))/2; print(A.min(0),A.max(0))
o=mesh('floor',[(-3,lo,-3),(3,lo,-3),(3,lo,3),(-3,lo,3)],[(0,3,2,1)]); o.data.materials.append(clay((0.3,0.3,0.32)))
h=np.array(S['head']); e=np.array(S['eye']); F=np.array(S['face']); s=np.cross([0,1,0],F)
kind=sys.argv[2] if len(sys.argv)>2 else 'all'
if kind=='all': v=[(c+np.array(q)*4.2,c,32) for q in((0.15,0.05,1),(-0.85,0.05,0.5),(0.8,0.05,-0.6),(0.85,0.05,.5))]; shots(WORK+'/%s_all.png'%which,v,(480,720),16)
else: v=[(e+F*0.75+np.array([0,0.03,0]),e+np.array([0,-0.0,0]),32),(e+(F*0.6+s*0.6)*0.9,h,34),(e-(F*0.5-s*0.5)*0.95+np.array([0,.1,0]),h,34)]; shots(WORK+'/%s_head.png'%which,v,(640,640),24)
