import numpy as np
from kit import box,lathe,rot,tube
SET={'builder':(56,0.82),'guard':(-28,0.92)}
def stand(which,S):
    ang,sc=SET[which]; R=rot((0,1,0),np.radians(ang)); so=[np.asarray(v) for n,v,f in S['soft'] if n in('sole','heel')]
    a=np.concatenate(so)@R.T; c=(a.min(0)+a.max(0))/2; lo=min(q[:,1].min() for q in so); H=0.105
    if which=='builder': c=c+np.array([0.0,0,-0.02])
    if which=='guard': c=c+np.array([0.0,0,0.0])
    go=lambda v:((np.asarray(v)@R.T)-np.array([c[0],lo,c[2]]))*sc+np.array([0,H-0.002,0])
    out={'body':(go(S['body'][0]),S['body'][1]),'soft':[(n,go(v),f) for n,v,f in S['soft']],'hard':[(go(v),f) for v,f in S['hard']]}
    ex=[]
    ex+= [box((0,0.035,0),(0.74,0.070,0.62) if which=='builder' else (0.70,0.070,0.60),ch=0.010),box((0,0.0865,0),(0.70,0.037,0.58) if which=='builder' else (0.655,0.037,0.555),ch=0.008)]
    soles=[go(v) for n,v,f in S['soft'] if n=='sole']; heels=[go(v) for n,v,f in S['soft'] if n=='heel']
    if which=='builder':       # Steinquader unter dem vorderen Fuß
        q=np.concatenate([soles[0],heels[0]]); t=q[:,1].min(); m=(q.min(0)+q.max(0))/2; ex.append(box((m[0]-0.015,(H+t)/2,m[2]),(0.215,t-H+0.004,0.205),rot((0,1,0),np.radians(9)),0.007))
    else:                       # Schiene mit Schwelle unter dem hinteren Fuß
        q=soles[0]; t=q[:,1].min(); i=q[:,1]<t+0.02; m=q[i].mean(0); print('Spitze hinten',m,t)
        if t>H+0.02: ex.append(box((m[0]-0.02,(H+t)/2,m[2]),(0.19,t-H+0.006,0.17),rot((0,1,0),np.radians(20)),0.007))
    ex.append(box((0,0.035,0.311 if which=='builder' else 0.301),(0.24,0.040,0.006),ch=0.002))
    out['hard']+=ex
    for k in('head','eye'): out[k]=go(np.array([S[k]]))[0]
    out['face']=R@np.asarray(S['face']); return out,None
