from pose import *
R='caucasian'
MAN={'macrodetails/caucasian-male-young':0.8,'macrodetails/caucasian-male-old':0.2,'macrodetails/universal-male-young-maxmuscle-averageweight':0.75,'macrodetails/universal-male-young-averagemuscle-averageweight':0.25,'macrodetails/proportions/male-young-maxmuscle-averageweight-idealproportions':0.7,
 'chin/chin-prominent-incr':0.4,'chin/chin-width-incr':0.3,'nose/nose-hump-incr':0.35,'cheek/l-cheek-bones-incr':0.5,'cheek/r-cheek-bones-incr':0.5}
WOMAN={'macrodetails/caucasian-female-young':1,'macrodetails/universal-female-young-averagemuscle-averageweight':0.7,'macrodetails/universal-female-young-maxmuscle-averageweight':0.3,'macrodetails/proportions/female-young-averagemuscle-averageweight-idealproportions':0.6,
 'breast/female-young-averagemuscle-averageweight-mincup-averagefirmness':0.9,'nose/nose-greek-incr':0.3}
def X(u): return 'expression/units/caucasian/'+u
GRIP=[(62,75,42),(66,78,42),(68,80,42),(66,80,42)]
def exists(d): return {k:v for k,v in d.items() if os.path.exists(D+'targets/'+k+'.target.gz') or print('fehlt',k)}
def builder():
    b=Body(exists({**MAN,X('eyebrows-left-down'):0.5,X('eyebrows-right-down'):0.5,X('mouth-compression'):0.4}))
    p=Poser(b)
    fl=b.head['foot.L'][1]-b.v[CUBE['joint-ground']].mean(0)[1]; print('Knöchelhöhe',fl)
    G=b.v[CUBE['joint-ground']].mean(0)[1]; b.ground=G
    p.move=np.array([0.02,-0.065,0.0])
    p.p['root']=[('turn',(0,1,0),-22),('turn',(1,0,0),4)]
    for n in('spine04','spine03','spine02','spine01'): p.p[n]=[('turn',(0,1,0),-9),('turn',(0,0,1),-2.5),('turn',(1,0,0),1)]
    p.p['neck01']=[('turn',(0,1,0),15)];p.p['neck02']=[('turn',(0,1,0),16)];p.p['neck03']=[('turn',(0,1,0),12)];p.p['head']=[('turn',(0,1,0),16),('turn',(1,0,0),8)]
    p.p['clavicle.R']=[('turn',(0,0,1),-14)]; p.p['clavicle.L']=[('turn',(0,1,0),-12),('turn',(0,0,1),10)]
    p.p['shoulder01.L']=[('turn',(0,1,0),-12)]
    p._go2()
    p.leg('L',(0.16,G+fl+0.17,0.29),(0.25,0.3,1),(0.25,0,1))
    p.leg('R',(-0.22,G+fl+0.005,-0.245),(-0.45,0,1),(-0.75,0,0.75))
    # Der Stiel liegt über der rechten Schulter, Kopf hinten oben
    grip=np.array([-0.17,0.62,0.18]); ax=norm((-0.42,0.42,-0.80)); b.haft=(grip,ax)
    hr=grip+ax*0.24; hl=grip-ax*0.10
    p.arm('R',hr+np.array([-0.045,-0.075,-0.03]),(-1,-0.5,-0.1),(0.35,0.75,0.45),(0.6,0.1,-0.8))
    p.arm('L',hl+np.array([0.07,-0.06,0.03]),(0.9,-0.6,0.5),(-0.75,0.35,-0.1),(-0.2,0.3,-0.9))
    for s in 'LR': p.fingers(s,GRIP); p.thumb(s)
    return b,p
def guard():
    b=Body(exists(WOMAN)); p=Poser(b)
    G=b.v[CUBE['joint-ground']].mean(0)[1]; b.ground=G; fl=b.head['foot.L'][1]-G
    p.move=np.array([0,-0.030,0.0])
    p.p['root']=[('turn',(0,1,0),14),('turn',(1,0,0),5),('turn',(0,0,1),-3)]
    for n in('spine04','spine03','spine02','spine01'): p.p[n]=[('turn',(0,1,0),-7),('turn',(0,0,1),4),('turn',(1,0,0),-2.5)]
    for n in('neck01','neck02','neck03','head'): p.p[n]=[('turn',(0,1,0),-7),('turn',(1,0,0),-4)]
    p.p['clavicle.R']=[('turn',(0,0,1),-22)]; p._go2()
    p.leg('R',(-0.10,G+fl+0.005,0.27),(-0.1,0,1),(-0.12,0,1))
    p.leg('L',(0.14,G+fl+0.095,-0.29),(0.25,0,1),(0.18,-0.75,0.8),up=(0.05,0.8,0.7))
    sh=p.pos('upperarm01.R')
    p.arm('R',sh+np.array([-0.20,0.42,0.22]),(-1,0,0.1),(-0.25,0.75,0.55),(0.3,-0.4,0.8))
    sh=p.pos('upperarm01.L')
    p.arm('L',sh+np.array([0.26,-0.40,-0.12]),(0.5,0,-1),(0.45,-0.75,0.0),(-0.8,-0.4,0.3))
    
    for s in 'LR': p.fingers(s,GRIP); p.thumb(s)
    return b,p
