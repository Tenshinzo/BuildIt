"""Baut models/yard/Geraete.glb: erst eine .blend-Zwischendatei schreiben, dann mit export.py ausgeben.

blender -b --python tools/blender/geraete.py -- zwischen.blend"""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import kit; from kit import *
out=sys.argv[sys.argv.index('--')+1]
DEF.update({'Spiel_Holz':((.62,.42,.24),0,.6,0),'Stoff_orange':((.86,.36,.06),0,.78,0),'Stoff_dunkel':((.11,.12,.14),0,.82,0),'Leder':((.20,.105,.05),0,.62,0),
 'Lack_rot':((.80,.10,.06),.0,.26,0),'Flamme':((.45,.75,1.0),0,.5,5.0),'Pappbecher':((.90,.86,.78),0,.65,0),'Kaffee_Huelle':((.36,.21,.11),0,.8,0)})
A,Dn,X=(1,0,0),(0,1,0),(0,0,1)
t=Tool(); root=bpy.context.scene.collection
hip,el,an=(0,.86,0),(-.215,1.03,0),(-.095,.04,0)
cur=[None]
def part(name,at):
    col=bpy.data.collections.new(name); root.children.link(col)
    bpy.context.view_layer.active_layer_collection=bpy.context.view_layer.layer_collection.children[name]
    t.f=lambda a,d,x:(a,d,x)
    cur[0]=t.empty(name,at,kind='PLAIN_AXES',size=.03)
    t.f=lambda a,d,x:(a+at[0],d+at[1],x+at[2])
old=t.add
def grain(o):
    """Holzmaserung laeuft entlang der laengsten Seite"""
    me=o.data; uv=me.uv_layers.new(name='UV'); L=max(range(3),key=lambda i:max(v.co[i] for v in me.vertices)-min(v.co[i] for v in me.vertices))
    for f in me.polygons:
        n=max(range(3),key=lambda i:abs(f.normal[i])); u=[i for i in range(3) if i not in (n,L)][0]
        for l in f.loop_indices:
            c=me.vertices[me.loops[l].vertex_index].co; uv.data[l].uv=(c[u]+o.location[u]*3.1+o.location[n]*1.7,c[L]+o.location[u]*2.3+o.location[n])
def add(*a,**k):
    o=old(*a,**k)
    if a[3]=='Spiel_Holz': grain(o)
    e=cur[0]; o.parent=e; o.matrix_parent_inverse=Matrix.Translation(-e.location); return o
t.add=add


D_,H,C,Y='Spiel_Stahl_dunkel','Spiel_Stahl_hell','Gehaeuse_orange','Spiel_Messing'
def bar(name,p,q,r,m,n=14):
    t.sweep(name,[p,q],r,r,m,e=2,side=(1,0,0) if abs(p[0]-q[0])<abs(p[2]-q[2])+abs(p[1]-q[1]) else (0,0,1),sub=0,n=n,steps=1)
def feet3(R,y0,y1,r,m='Spiel_Stahl_dunkel'):
    for i in range(3):
        w=math.tau*i/3+math.pi/2; c,s=math.cos(w),math.sin(w)
        t.sweep('Bein',[(c*.03,y1,s*.03),(c*R*.55,(y0+y1)*.52,s*R*.55),(c*R,y0+.02,s*R)],r,r,m,e=2,side=(-s,0,c),sub=1,n=12)
        t.lathe('Gummifuss',[(0,0),(.030,0),(.034,.010),(.026,.034),(0,.036)],'Gummi',(c*R,0,s*R),'d',28,.002)

part('Materialkiste',(0,0,0))      # oben offen, Boden innen auf 0,07
t.box('Boden',(0,.055,0),(.700,.030,.420),'Spiel_Holz',.004)
for x in (-1,1):
    t.box('Kufe',(x*.230,.020,0),(.070,.040,.460),D_,.008)
    for z in (-1,1): t.box('Eckpfosten',(x*.350,.235,z*.210),(.060,.450,.060),C,.010,4)
    for i in range(3): t.box('Seitenbrett',(x*.355,.125+i*.115,0),(.020,.100,.370),'Spiel_Holz',.005)
    t.box('Seitenrahmen',(x*.352,.445,0),(.044,.030,.420),D_,.007)
    t.sweep('Tragegriff',[(x*.358,.345,-.080),(x*.376,.350,-.070),(x*.378,.350,0),(x*.376,.350,.070),(x*.358,.345,.080)],.009,.013,'Gummi',side=(0,1,0),sub=1,n=12)
for z in (-1,1):
    for i in range(3): t.box('Laengsbrett',(0,.125+i*.115,z*.214),(.650,.100,.020),'Spiel_Holz',.005)
    t.box('Laengsrahmen',(0,.445,z*.212),(.660,.030,.044),D_,.007)
    t.box('Schild',(0,.240,z*.228),(.200,.090,.010),D_,.004)

LED=[]
def lamp_head(name,at,w,h,tilt):
    """Lampenkopf, tilt neigt nach unten. Das Leuchtglas kommt in LED und wird ein eigenes Teil."""
    f=t.f; c,s=math.cos(tilt),math.sin(tilt)
    g=lambda a,d,x:(a+at[0],at[1]+d*c+x*s,at[2]-d*s+x*c)
    def draw(kind):
        k=t.f; t.f=lambda a,d,x:k(*g(a,d,x))
        if kind=='kopf':
            t.box(name,(0,0,.012),(w,h,.060),C,.012,4); t.box('Rahmen',(0,0,-.020),(w*.94,h*.92,.016),D_,.005)
            for i in range(5): t.box('Kuehlrippe',((i-2)*w*.17,0,.046),(.010,h*.8,.026),D_,.003,2)
        else:
            n=max(2,round(w/.07)); m=max(2,round(h/.07))
            for i in range(n):
                for j in range(m): t.box('LED',((i-(n-1)/2)*w*.86/n,(j-(m-1)/2)*h*.82/m,-.0285),(w*.74/n,h*.70/m,.008),'Lampenlicht',.003,2)
        t.f=k
    draw('kopf'); LED.append(draw)
def glass(name,at):
    part(name,at)
    for d in LED: d('glas')
    LED.clear()
DEF['Lampenlicht']=((1.0,.90,.70),0,.4,5.0)

part('Baustrahler',(1.6,0,0))
feet3(.330,0,.62,.013)
t.lathe('Nabe',[(0,.55),(.030,.55),(.034,.56),(.034,.66),(.030,.67),(0,.67)],C,(0,0,0),'d',40)
t.lathe('Stange',[(0,.40),(.017,.40),(.017,1.62),(0,1.62)],H,(0,0,0),'d',28)
for y in (.95,1.28): t.lathe('Klemme',[(0,y),(.026,y),(.026,y+.06),(0,y+.06)],D_,(0,0,0),'d',32)
t.box('Quertraeger',(0,1.620,0),(.520,.034,.034),D_,.008)
for x in (-1,1):
    lamp_head('Strahler',(x*.150,1.740,-.022),.270,.180,.12)
    for q in (-1,1): t.box('Buegel',(x*.150+q*.140,1.680,-.012),(.009,.150,.028),D_,.003)
glass('Baustrahler_Glas',(1.6,0,0))

part('Flutlichtmast',(3.2,0,0))
for x in (-1,1):
    bar('Fussrohr',(x*.720,.035,-.42),(x*.720,.035,.42),.030,D_)
    for z in (-1,1): t.lathe('Tellerfuss',[(0,0),(.034,0),(.038,.010),(.030,.040),(0,.040)],'Gummi',(x*.720,0,z*.405),'d',28)
    bar('Querrohr',(x*.720,.040,0),(0,.040,0),.028,D_); bar('Strebe',(x*.720,.050,0),(x*.060,1.10,0),.020,D_)
t.box('Generator',(0,.360,0),(.620,.480,.420),C,.030,4)
t.box('Generatorfuss',(0,.095,0),(.560,.070,.360),D_,.010)
for x in (-1,1):
    for i in range(6): t.box('Lueftung',(x*.310,.420,-.125+i*.050),(.010,.200,.022),'Gummi',.004)
t.box('Schaltfeld',(0,.420,-.213),(.260,.160,.012),'Kunststoff_dunkel',.005)
t.box('Taste',(-.060,.430,-.222),(.040,.040,.012),'LED_gruen',.005)
t.lathe('Mast_unten',[(0,.55),(.058,.55),(.058,3.10),(.066,3.10),(.066,3.22),(0,3.22)],H,(0,0,0),'d',44)
t.lathe('Mast_oben',[(0,3.2),(.040,3.2),(.040,6.0),(0,6.0)],H,(0,0,0),'d',40)
t.lathe('Klemme',[(0,3.02),(.074,3.02),(.074,3.12),(0,3.12)],C,(0,0,0),'d',44)
t.box('Quertraeger',(0,6.0,0),(1.300,.060,.060),D_,.010)
for i in range(4):
    x=-.48+i*.32; lamp_head('Fluter',(x,5.860,-.060),.285,.240,.55)
    for q in (-1,1): t.box('Buegel',(x+q*.148,5.930,-.030),(.009,.150,.040),D_,.003)
glass('Flutlichtmast_Glas',(3.2,0,0))

part('Seilpfosten',(5.0,0,0))      # Seil bei y = 1,985
t.lathe('Fussplatte',[(0,0),(.200,0),(.208,.010),(.200,.032),(.090,.062),(0,.062)],D_,(0,0,0),'d',64,.004)
t.lathe('Pfosten',[(0,.05),(.046,.05),(.042,2.240),(0,2.240)],C,(0,0,0),'d',48)
for y in (.50,.95,1.40): t.lathe('Ring',[(.036,y),(.0490,y),(.0490,y+.09),(.036,y+.09)],'Gehaeuse_weiss',(0,0,0),'d',48)
for i in range(4):
    w=math.tau*i/4+math.pi/4; c,s=math.cos(w),math.sin(w); bar('Strebe',(c*.165,.04,s*.165),(c*.038,.34,s*.038),.011,D_)
t.lathe('Schelle',[(.040,1.925),(.058,1.925),(.058,2.045),(.040,2.045)],D_,(0,0,0),'d',44)
t.lathe('Oese',[(.022,-.012),(.038,-.012),(.044,0),(.038,.012),(.022,.012),(.018,0),(.022,-.012)],Y,(0,1.985,0),'x',40,.002)
for z in (-1,1): t.lathe('Seilauge',[(.012,-.008),(.024,-.008),(.028,0),(.024,.008),(.012,.008)],Y,(0,1.985,z*.066),'x',36,.001)
t.lathe('Kappe',[(0,2.230),(.052,2.230),(.052,2.262),(.030,2.294),(0,2.300)],'Glut_orange',(0,0,0),'d',36)

part('Aufzug_Rahmen',(7.2,0,0))
for x in (-1,1):
    t.box('Schiene',(x*.600,1.550,-.420),(.070,3.100,.100),D_,.010)
    t.box('Laufnut',(x*.562,1.550,-.420),(.010,3.000,.034),H,.003)
    for i in range(4): t.box('Warnstreifen',(x*.600,.20+i*.90,-.366),(.050,.220,.012),C,.004)
t.box('Kopftraeger',(0,3.060,-.420),(1.270,.080,.100),D_,.010); t.box('Motor',(0,2.950,-.420),(.260,.150,.130),C,.020,4)
t.lathe('Seiltrommel',[(0,-.150),(.050,-.150),(.050,.150),(0,.150)],H,(0,2.850,-.420),'a',36)
t.box('Fussrahmen',(0,.020,0),(1.200,.040,1.140),D_,.010)
for y in (1.15,2.75):
    t.box('Bedienkasten',(.600,y,-.345),(.130,.220,.070),C,.014,4); t.box('Pfeil_hoch',(.600,y+.045,-.308),(.050,.050,.014),'LED_gruen',.008); t.box('Pfeil_runter',(.600,y-.045,-.308),(.050,.050,.014),'Glut_orange',.008)
part('Aufzug_Plattform',(7.2,.6,0))      # Ursprung in der Mitte der Platte, 0,08 dick
t.box('Platte',(0,-.006,0),(1.090,.066,.970),D_,.008)
for i in range(7): t.box('Trittleiste',(0,.032,-.39+i*.13),(.960,.014,.050),H,.004,2)
for x in (-1,1):
    t.box('Kante',(x*.530,.014,0),(.040,.052,.980),C,.007); t.box('Fuehrung',(x*.545,.080,-.420),(.040,.200,.070),H,.008)

part('Drohne',(0,2.0,2.4))
t.loft('Rumpf',[((0,y,0),A,X,hu,hv,3.2) for y,hu,hv in [(-.052,.080,.110),(-.040,.112,.146),(.014,.120,.154),(.048,.098,.130),(.064,.060,.086)]],'Gehaeuse_weiss',n=28,sub=2)
t.box('Streifen',(0,-.004,0),(.244,.020,.312),C,.007)
t.loft('Kamera',[((0,-.026,z),A,Dn,hu,hv,2) for z,hu,hv in [(-.130,.036,.030),(-.166,.036,.030),(-.182,.026,.022)]],'Kunststoff_dunkel',n=20,sub=1)
t.lathe('Linse',[(0,-.191),(.015,-.191),(.018,-.186),(.018,-.172),(0,-.172)],'Glut_blau',(0,-.026,0),'x',28)
for x in (-1,1):
    for z in (-1,1):
        t.sweep('Ausleger',[(x*.070,.008,z*.085),(x*.170,.028,z*.178),(x*.262,.036,z*.262)],.014,.019,D_,side=(0,1,0),sub=1,n=14)
        c=(x*.270,0,z*.270)
        t.lathe('Motor',[(0,.008),(.028,.008),(.031,.014),(.028,.070),(0,.074)],C,c,'d',36)
        t.lathe('Schutzring',[(.158,.070),(.164,.066),(.170,.072),(.170,.104),(.164,.110),(.158,.104)],'Kunststoff_dunkel',c,'d',56,.001)
        for i in range(3):
            w=math.tau*i/3+.5; bar('Speiche',(c[0]+math.cos(w)*.02,.050,c[2]+math.sin(w)*.02),(c[0]+math.cos(w)*.163,.076,c[2]+math.sin(w)*.163),.004,'Kunststoff_dunkel',8)
    t.box('Greifer',(x*.100,-.085,0),(.012,.080,.100),D_,.004)
part('Drohnenrotor',(1.4,2.0,2.4))      # viermal bei (+-0,27, 0,092, +-0,27)
t.lathe('Nabe',[(0,-.016),(.012,-.016),(.012,.008),(.006,.014),(0,.014)],D_,(0,0,0),'d',24)
for x in (-1,1): t.box('Blatt',(x*.080,0,0),(.138,.004,.022),'Gummi',.0015,2)
part('Drohnenladung',(2.2,2.0,2.4))
t.box('Paket',(0,-.230,0),(.250,.200,.250),'Spiel_Holz',.010)
for x in (-1,1): t.box('Gurt',(x*.070,-.230,0),(.024,.206,.256),D_,.003)
t.box('Oese',(0,-.122,0),(.060,.024,.040),D_,.005)

part('Auftragsmarke',(3.0,1.0,2.4))      # Ring am Boden, Pfeil auf 1,0
t.lathe('Ring',[(.400,.008),(.436,.008),(.440,.020),(.436,.032),(.400,.032),(.396,.020),(.400,.008)],'Glut_orange',(0,0,0),'d',72,.002)
t.loft('Pfeil',[((0,y,0),A,X,h,h,2) for y,h in [(.780,.004),(.795,.016),(.960,.098),(1.000,.110),(1.035,.100)]],'Glut_orange',n=24,sub=1)

part('Spendenbox',(4.2,0,2.4))      # 0,44 x 1,27 x 0,32, Schlitz im Deckel
t.box('Fussplatte',(0,.020,0),(.400,.040,.320),D_,.012); t.box('Saeule',(0,.460,0),(.110,.880,.110),D_,.014)
t.box('Kasten',(0,1.060,0),(.400,.340,.280),C,.026,5)
for z in (-1,1): t.box('Schriftfeld',(0,1.070,z*.1395),(.320,.190,.006),'Kunststoff_dunkel',.002)
for z in (-1,1): t.box('Deckel',(0,1.246,z*.0850),(.440,.040,.150),D_,.010)
for x in (-1,1): t.box('Deckelsteg',(x*.155,1.246,0),(.130,.040,.040),D_,.004)
for x in (-1,1): t.box('Schlitzrand',(0,1.264,x*.013),(.190,.010,.006),Y,.002)
t.lathe('Schloss',[(0,-.150),(.016,-.150),(.018,-.146),(.018,-.136),(0,-.136)],Y,(.150,.945,0),'x',28)
part('Kaffeetisch',(5.6,0,2.4))      # 0,75 x 0,45, Platte auf 0,75, vorn ist -z
t.box('Platte',(0,.733,0),(.750,.034,.450),'Spiel_Holz',.010,4)
t.box('Zarge',(0,.700,0),(.640,.034,.340),D_,.006)
for x in (-1,1):
    for z in (-1,1): t.sweep('Bein',[(x*.290,.700,z*.140),(x*.315,.360,z*.165),(x*.335,.020,z*.185)],.014,.014,D_,e=2.4,side=(0,0,1),sub=1,n=14); t.lathe('Gummifuss',[(0,0),(.022,0),(.024,.006),(.019,.026),(0,.028)],'Gummi',(x*.335,0,z*.185),'d',28,.002)
    bar('Strebe',(x*.322,.240,-.172),(x*.322,.240,.172),.008,D_)
t.box('Ablage',(0,.246,0),(.650,.018,.300),'Spiel_Holz',.005)
t.box('Kaffeekiste',(-.150,.320,.010),(.240,.130,.200),C,.012); t.box('Kistendeckel',(-.150,.390,.010),(.250,.018,.210),D_,.005)
K=(-.215,0,.080)
t.lathe('Kanne',[(0,.750),(.058,.750),(.064,.756),(.066,.780),(.064,.905),(.052,.945),(.042,.962),(0,.964)],H,K,'d',64,.004)
t.lathe('Kannenring',[(.060,.785),(.0685,.785),(.0685,.815),(.060,.815),(.060,.785)],C,K,'d',64,.001)
t.lathe('Kannendeckel',[(0,.960),(.044,.960),(.046,.968),(.042,.984),(.014,.990),(.014,1.002),(0,1.004)],'Kunststoff_dunkel',K,'d',48,.002)
t.sweep('Kannengriff',[(K[0]-.058,.905,K[2]),(K[0]-.104,.910,K[2]),(K[0]-.113,.855,K[2]),(K[0]-.102,.805,K[2]),(K[0]-.060,.800,K[2])],.0075,.011,'Kunststoff_dunkel',side=(0,0,1),sub=1,n=14)
t.sweep('Tuelle',[(K[0]+.045,.920,K[2]),(K[0]+.070,.940,K[2]),(K[0]+.088,.956,K[2])],.012,.014,H,side=(0,0,1),sub=1,n=14)
t.box('Tablett',(.115,.756,-.010),(.400,.010,.300),'Kunststoff_dunkel',.004)
for i,(x,z,w) in enumerate([(.000,-.085,.5),(.115,-.075,1.4),(.235,-.090,-.4),(.020,.055,2.6),(.160,.070,.2)]):
    y=.761; c=(x,y,z); q=lambda r,h:(x+math.cos(w)*r,y+h,z+math.sin(w)*r)
    t.lathe('Tasse',[(0,0),(.026,0),(.030,.004),(.037,.040),(.039,.078),(.0355,.078),(.033,.040),(.027,.008),(0,.008)],'Gehaeuse_weiss',c,'d',48,.001)
    t.lathe('Streifen',[(.0345,.030),(.0372,.030),(.0388,.050),(.0360,.050),(.0345,.030)],(C,'Gehaeuse_blau','Gehaeuse_violett')[i%3],c,'d',48,.0004)
    if i<3: t.lathe('Kaffee',[(0,.060),(.0345,.060),(.0345,.064),(0,.064)],'Kaffee_Huelle',c,'d',40,.0004)
    t.sweep('Henkel',[q(.034,.062),q(.058,.062),q(.062,.040),q(.052,.020),q(.031,.018)],.0042,.0065,'Gehaeuse_weiss',side=(-math.sin(w),0,math.cos(w)),sub=1,n=12)
t.lathe('Zuckerdose',[(0,.750),(.032,.750),(.036,.758),(.036,.795),(.032,.803),(.008,.808),(.008,.818),(0,.820)],'Gehaeuse_weiss',(-.240,0,-.110),'d',40,.002)

bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=out,compress=True); print('OK',len(t.objs))
