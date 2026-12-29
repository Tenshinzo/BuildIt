"""Baut models/figure/Ausruestung.glb: erst eine .blend-Zwischendatei schreiben, dann mit export.py ausgeben.

blender -b --python tools/blender/ausruestung.py -- zwischen.blend"""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import kit; from kit import *
out=sys.argv[sys.argv.index('--')+1]
DEF.update({'Stoff_orange':((.86,.36,.06),0,.78,0),'Stoff_dunkel':((.11,.12,.14),0,.82,0),'Leder':((.20,.105,.05),0,.62,0),
 'Lack_rot':((.80,.10,.06),.0,.26,0),'Flamme':((.45,.75,1.0),0,.5,5.0),'Schweissglas':((.02,.10,.05),.3,.08,0),'Pappbecher':((.90,.86,.78),0,.65,0),'Kaffee_Huelle':((.36,.21,.11),0,.8,0)})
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
def add(*a,**k):
    o=old(*a,**k); e=cur[0]; o.parent=e; o.matrix_parent_inverse=Matrix.Translation(-e.location); return o
t.add=add

part('Frachtrucksack',hip)
t.loft('Sack',[((0,d,z),A,X,hu,hv,3.6) for d,z,hu,hv in [(.095,.215,.105,.062),(.115,.215,.128,.080),(.200,.220,.137,.090),(.330,.220,.137,.090),(.425,.212,.130,.082),(.450,.208,.112,.066)]],'Stoff_orange',n=28,sub=2)
t.loft('Deckel',[((0,d,z),A,X,hu,hv,3.4) for d,z,hu,hv in [(.440,.212,.130,.080),(.455,.214,.140,.092),(.490,.212,.138,.090),(.510,.206,.112,.068)]],'Stoff_dunkel',n=28,sub=2)
t.lathe('Rolle',[(0,-.165),(.036,-.165),(.043,-.158),(.043,.158),(.036,.165),(0,.165)],'Stoff_dunkel',(0,.552,.205),'a',40,.003)
for x in (-1,1):
    t.lathe('Rollengurt',[(.040,-.010),(.0465,-.010),(.0465,.010),(.040,.010)],'Stoff_orange',(x*.085,.552,.205),'a',40)
    t.loft('Seitentasche',[((x*.150,d,.215),A,X,hu,hv,3) for d,hu,hv in [(.125,.022,.048),(.150,.030,.056),(.235,.030,.056),(.262,.024,.048)]],'Stoff_dunkel',n=20,sub=2)
    t.box('Riemen',(x*.075,.285,.3095),(.022,.330,.006),'Stoff_dunkel',.0025)
    t.box('Schnalle',(x*.075,.400,.3135),(.032,.026,.010),'Spiel_Stahl_dunkel',.003)
    t.sweep('Traggurt',[(x*.085,.455,.135),(x*.092,.535,.070),(x*.098,.520,-.020),(x*.105,.420,-.105),(x*.118,.300,-.120),(x*.150,.190,-.040),(x*.140,.140,.110)],.0050,.0200,'Stoff_dunkel',side=(1,0,0),sub=1,n=12)
t.loft('Fronttasche',[((0,d,z),A,X,hu,hv,3.2) for d,z,hu,hv in [(.140,.305,.060,.018),(.160,.312,.070,.026),(.260,.312,.070,.026),(.285,.305,.060,.018)]],'Stoff_orange',n=24,sub=2)
t.box('Reflexstreifen',(0,.345,.3105),(.120,.018,.004),'LED_weiss',.0015)

part('Jetpack',hip)
for y in (.180,.400): t.box('Halter',(0,y,.128),(.330,.034,.022),'Spiel_Stahl_dunkel',.006)
for x in (-1,1):
    c=(x*.190,0,.160)
    t.lathe('Tank',[(0,.490),(.020,.487),(.040,.474),(.052,.450),(.055,.425),(.055,.150),(.050,.125),(.034,.110),(0,.110)],'Lack_rot',c,'d',56,.004)
    for y in (.180,.400): t.lathe('Tankband',[(.050,y-.013),(.0580,y-.013),(.0580,y+.013),(.050,y+.013)],'Spiel_Stahl_dunkel',c,'d',56)
    t.lathe('Zierring',[(.050,.300),(.0565,.300),(.0565,.330),(.050,.330)],'Gehaeuse_weiss',c,'d',56)
    t.lathe('Hals',[(0,.120),(.026,.120),(.022,.098),(.022,.088),(0,.088)],'Spiel_Messing',c,'d',40)
    t.lathe('Duese',[(.016,.094),(.024,.094),(.030,.070),(.046,.030),(.043,.029),(.026,.068),(.016,.090)],'Spiel_Stahl_dunkel',c,'d',56,.0008)
    t.lathe('Ventil',[(0,.485),(.010,.485),(.010,.503),(.017,.505),(.017,.517),(0,.519)],'Spiel_Messing',c,'d',28)
    t.sweep('Schlauch',[(x*.190,.105,.130),(x*.170,.120,.095),(x*.130,.170,.100),(x*.080,.200,.110)],.0075,.0075,'Gummi',side=(0,0,1),e=2,sub=1,n=12)

part('Flamme',(-.190,.86+.040,.160))
t.lathe('Flammenkegel',[(.030,.0),(.034,-.030),(.031,-.090),(.021,-.190),(.010,-.280),(0,-.340)],'Flamme',(0,0,0),'d',32,0)
part('Zusatztanks',hip)
for x in (-1,1):
    c=(x*.262,0,.178)
    t.lathe('Zusatztank',[(0,.410),(.012,.408),(.023,.398),(.027,.380),(.027,.215),(.023,.198),(.012,.190),(0,.188)],'Gehaeuse_weiss',c,'d',40,.003)
    for y in (.235,.360): t.box('Tankhalter',(x*.232,y,.172),(.050,.018,.016),'Spiel_Stahl_dunkel',.004)
part('Schwebeduesen',hip)
for x in (-1,1):
    c=(x*.190,0,.160)
    t.lathe('Schwebering',[(.050,.036),(.066,.036),(.070,.042),(.070,.054),(.066,.060),(.050,.060)],'Spiel_Stahl_hell',c,'d',56)
    t.lathe('Schwebelicht',[(.052,.0335),(.064,.0335),(.064,.037),(.052,.037)],'Glut_blau',c,'d',56,.0006)
part('Energiezelle',hip)      # unbegrenzter Treibstoff, liegt zwischen den Duesen
t.lathe('Zelle',[(0,-.100),(.022,-.100),(.026,-.094),(.026,.094),(.022,.100),(0,.100)],'Glut_blau',(0,.060,.170),'a',40,.002)
for x in (-1,1):
    t.lathe('Zellenkappe',[(0,-.022),(.029,-.022),(.032,-.018),(.032,.018),(.029,.022),(0,.022)],'Spiel_Stahl_dunkel',(x*.100,.060,.170),'a',40)
    t.sweep('Zellenleitung',[(x*.118,.060,.170),(x*.140,.066,.170),(x*.164,.090,.164)],.006,.006,'Spiel_Messing',side=(0,0,1),e=2,sub=1,n=12)
for i in (-1,1): t.lathe('Zellenring',[(.024,i*.034-.005),(.0295,i*.034-.005),(.0295,i*.034+.005),(.024,i*.034+.005)],'Spiel_Stahl_dunkel',(0,.060,.170),'a',40)
part('Leitflossen',hip)
for x in (-1,1):
    for q in (0,1):
        dx,dz=(x,.25) if q==0 else (0,1); L=math.hypot(dx,dz); dx/=L; dz/=L; nx,nz=-dz,dx
        pts=[(.050,.260),(.112,.170),(.112,.118),(.050,.150)]
        vs=[t.P((x*.190+dx*r+nx*s,y,.160+dz*r+nz*s)) for s in (-.0045,.0045) for r,y in pts]
        t.add('Leitflosse',vs,[(0,1,2,3),(7,6,5,4)]+[(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)],'Gehaeuse_orange',bevel=.003)

part('Kartenrolle',hip)      # Blaupause quer hinten am Guertel
t.lathe('Papier',[(.006,-.150),(.020,-.150),(.022,-.148),(.022,.148),(.020,.150),(.006,.150)],'Pappbecher',(0,-.050,.150),'a',40,.001)
t.lathe('Blaudruck',[(.0215,-.060),(.0228,-.060),(.0228,.060),(.0215,.060)],'Gehaeuse_blau',(0,-.050,.150),'a',40,.0003)
for x in (-1,1): t.lathe('Schlaufe',[(.0220,-.009),(.0265,-.009),(.0265,.009),(.0220,.009)],'Leder',(x*.095,-.050,.150),'a',40,.001); t.box('Schlaufenband',(x*.095,-.030,.128),(.018,.050,.008),'Leder',.002)

part('Funkgeraet',hip)      # Walkie-Talkie vorn links an der Brust
t.box('Funkgehaeuse',(-.078,.340,-.153),(.050,.098,.030),'Kunststoff_dunkel',.007,4)
t.box('Funkrahmen',(-.078,.340,-.153),(.054,.060,.024),'Gehaeuse_orange',.006,4)
t.box('Funkanzeige',(-.078,.367,-.1685),(.034,.022,.003),'Glut_blau',.001)
for i in range(4): t.box('Lautsprecher',(-.078,.340-.009*i,-.1685),(.030,.0035,.003),'Spiel_Stahl_dunkel',.001)
t.box('Sprechtaste',(-.1055,.345,-.153),(.005,.030,.014),'Gummi',.002)
t.lathe('Drehknopf',[(0,.386),(.008,.386),(.008,.400),(.0065,.402),(0,.402)],'Spiel_Stahl_hell',(-.078,0,-.153),'d',24,.001)
t.lathe('Antenne',[(0,.384),(.0065,.384),(.0065,.398),(.0045,.402),(.0040,.468),(.0055,.471),(.0055,.480),(0,.482)],'Gummi',(-.095,0,-.153),'d',24,.001)
t.box('Funkklammer',(-.078,.352,-.134),(.026,.050,.014),'Spiel_Stahl_dunkel',.003)
part('Funklicht',hip)      # leuchtet nur beim Funken
t.lathe('Funklampe',[(0,.386),(.0058,.386),(.0058,.392),(.0042,.396),(0,.398)],'LED_gruen',(-.062,0,-.153),'d',24,.001)

part('Schubsgewehr',(2.4,1.1,0))      # Ursprung am Griff, schiesst nach -z
t.box('Gehaeuse',(0,.056,-.095),(.050,.070,.350),'Gehaeuse_blau',.014,5)
t.box('Zierstreifen',(0,.056,-.110),(.0525,.012,.260),'Gehaeuse_weiss',.003)
t.box('Schaft',(0,.040,.185),(.040,.080,.220),'Gehaeuse_orange',.014,5)
t.box('Schaftkappe',(0,.034,.302),(.044,.110,.024),'Gummi',.009,4)
t.box('Wangenauflage',(0,.088,.180),(.034,.022,.130),'Gummi',.008,4)
t.sweep('Griff',[(0,.030,-.004),(0,-.010,.004),(0,-.050,.018),(0,-.082,.030)],.021,.0165,'Gummi',side=(1,0,0),sub=1,n=16)
t.sweep('Abzugbuegel',[(0,.022,-.030),(0,-.012,-.038),(0,-.018,-.062),(0,-.006,-.086),(0,.024,-.092)],.0035,.007,'Spiel_Stahl_dunkel',side=(1,0,0),sub=1,n=10)
t.sweep('Abzug',[(0,.022,-.052),(0,.006,-.056),(0,-.006,-.050)],.003,.005,'Spiel_Messing',side=(1,0,0),sub=1,n=10)
t.box('Vorderschaft',(0,.040,-.340),(.044,.048,.170),'Kunststoff_dunkel',.014,5)
for i in range(4): t.box('Griffrille',(0,.040,-.290-.032*i),(.0465,.030,.008),'Gummi',.002)
t.lathe('Lauf',[(0,-.250),(.0165,-.250),(.0165,-.700),(0,-.700)],'Spiel_Stahl_dunkel',(0,.068,0),'x',40,.001)
t.lathe('Laufring',[(.012,-.520),(.0215,-.520),(.0215,-.500),(.012,-.500)],'Spiel_Messing',(0,.068,0),'x',40)
t.lathe('Trichter',[(.016,-.690),(.024,-.690),(.028,-.705),(.029,-.760),(.041,-.800),(.036,-.800),(.022,-.758),(.016,-.700)],'Gehaeuse_orange',(0,.068,0),'x',48,.002)
t.lathe('Druckflasche',[(0,-.255),(.010,-.255),(.021,-.245),(.023,-.230),(.023,-.130),(.018,-.118),(0,-.116)],'Lack_rot',(0,.002,0),'x',40,.002)
t.lathe('Fernrohr',[(0,-.190),(.0270,-.190),(.0270,-.150),(.0175,-.125),(.0175,.030),(.0230,.050),(.0230,.085),(0,.085)],'Kunststoff_dunkel',(0,.140,0),'x',48,.0015)
t.lathe('Linse',[(0,-.1915),(.0225,-.1915),(.0225,-.1890),(0,-.1890)],'Glut_blau',(0,.140,0),'x',40,.0005)
t.lathe('Augenring',[(.0190,.080),(.0250,.080),(.0250,.094),(.0190,.094)],'Gummi',(0,.140,0),'x',40,.001)
t.lathe('Stellrad',[(0,.155),(.011,.155),(.011,.170),(0,.171)],'Spiel_Stahl_hell',(0,0,-.045),'d',28)
for z in (-.100,.010): t.box('Fernrohrhalter',(0,.108,z),(.018,.040,.022),'Spiel_Stahl_dunkel',.003)

part('Schweissset',(3.4,0,0))      # tragbares Schweissgeraet, steht mit der Unterseite auf 0, vorn ist -z
t.box('Gehaeuse',(0,.150,0),(.170,.220,.300),'Gehaeuse_orange',.018,5)
for z in (-1,1): t.box('Endkappe',(0,.150,z*.158),(.184,.236,.030),'Kunststoff_dunkel',.014,5)
for x in (-1,1):
    for z in (-1,1): t.box('Fuss',(x*.066,.016,z*.135),(.034,.032,.050),'Gummi',.008,4)
    for i in range(6): t.box('Luftschlitz',(x*.0855,.105+.017*i,.040),(.003,.007,.130),'Kunststoff_dunkel',.001)
    t.box('Zierstreifen',(x*.0855,.225,-.010),(.003,.012,.260),'Gehaeuse_weiss',.001)
t.sweep('Tragebuegel',[(0,.255,-.110),(0,.300,-.100),(0,.325,-.060),(0,.330,0),(0,.325,.060),(0,.300,.100),(0,.255,.110)],.011,.015,'Gummi',side=(1,0,0),sub=1,n=16)
for z in (-1,1): t.box('Buegelhalter',(0,.262,z*.110),(.050,.014,.040),'Spiel_Stahl_dunkel',.004)
t.box('Bedienfeld',(0,.180,-.1745),(.140,.130,.006),'Spiel_Stahl_dunkel',.004)
t.box('Anzeige',(-.026,.212,-.1785),(.066,.034,.004),'Glut_blau',.002)
t.box('Netzlampe',(.036,.218,-.1785),(.012,.012,.004),'LED_gruen',.002)
for x,y,r in ((.040,.180,.019),(-.030,.162,.015)):
    t.lathe('Regler',[(0,-.196),(r*.9,-.196),(r,-.193),(r,-.176),(0,-.176)],'Gummi',(x,y,0),'x',36,.0015)
    t.box('Reglerstrich',(x,y+r*.5,-.1965),(.0028,r*.8,.002),'Gehaeuse_weiss',.0006)
for x in (-.044,.044):
    t.lathe('Buchse',[(0,-.190),(.013,-.190),(.017,-.186),(.017,-.168),(0,-.168)],'Spiel_Messing',(x,.078,0),'x',36,.001)
    t.lathe('Buchsenloch',[(0,-.1915),(.007,-.1915),(.007,-.189),(0,-.189)],'Gummi',(x,.078,0),'x',28,.0003)
part('Schweissbrenner',(4.0,1.0,0))      # Drahtspitze im Ursprung, die Naht liegt bei -y, der Griff laeuft nach +z
t.lathe('Draht',[(0,0),(.0010,0),(.0010,.014),(0,.014)],'Spiel_Stahl_hell',(0,0,0),'d',12,0)
t.lathe('Kontaktrohr',[(0,.008),(.0026,.008),(.0036,.013),(.0036,.030),(0,.030)],'Spiel_Messing',(0,0,0),'d',24,.0004)
t.lathe('Gasduese',[(.0072,.010),(.0090,.010),(.0112,.024),(.0112,.054),(.0092,.058),(.0060,.058),(.0060,.026)],'Spiel_Messing',(0,0,0),'d',40,.0008)
t.lathe('Isolierring',[(0,.056),(.0118,.056),(.0118,.066),(.0095,.069),(0,.069)],'Gummi',(0,0,0),'d',36,.001)
t.sweep('Brennerhals',[(0,.060,0),(0,.088,.003),(0,.112,.018),(0,.130,.044),(0,.140,.070)],.0072,.0072,'Spiel_Stahl_hell',side=(1,0,0),e=2,sub=1,n=16)
t.sweep('Brennergriff',[(0,.136,.058),(0,.146,.090),(0,.158,.135),(0,.168,.185),(0,.172,.215)],.0175,.0155,'Gehaeuse_orange',side=(1,0,0),sub=1,n=18)
t.sweep('Griffpolster',[(0,.150,.100),(0,.158,.135),(0,.165,.170)],.0190,.0168,'Gummi',side=(1,0,0),sub=1,n=18)
t.box('Brennertaste',(0,.128,.092),(.012,.007,.036),'Lack_rot',.0025)
t.sweep('Knickschutz',[(0,.171,.208),(0,.173,.232),(0,.173,.256)],.0105,.0105,'Gummi',side=(1,0,0),e=2,sub=1,n=16,flare=lambda k:1-.35*k)

part('Visier',(4.6,1.0,0))      # Ursprung ist das Gelenk am Helm, heruntergeklappt vor dem Gesicht
def schale(name,a0,a1,rows,m,dick=.006,out=0,bevel=.0025,n=28):
    """gebogene Platte um das Gesicht: rows sind (y, Halbachse x, Halbachse z), Winkel ab vorn"""
    vs=[]; fs=[]; w=n+1; h=len(rows)
    for s_ in (0,1):
        for y,rx,rz in rows:
            for i in range(w):
                a=math.radians(a0+(a1-a0)*i/n); o=out+dick*s_
                vs.append(t.P((math.sin(a)*(rx+o),y,-math.cos(a)*(rz+o))))
    q=lambda s_,j,i:s_*w*h+j*w+i
    for j in range(h-1):
        for i in range(n):
            fs.append((q(0,j,i),q(0,j,i+1),q(0,j+1,i+1),q(0,j+1,i))); fs.append((q(1,j,i),q(1,j+1,i),q(1,j+1,i+1),q(1,j,i+1)))
    for i in range(n):
        for j in (0,h-1): fs.append((q(0,j,i),q(0,j,i+1),q(1,j,i+1),q(1,j,i)))
    for j in range(h-1):
        for i in (0,n): fs.append((q(0,j,i),q(0,j+1,i),q(1,j+1,i),q(1,j,i)))
    return t.add(name,vs,fs,m,bevel=bevel,seg=3)
form=[(.014,.184,.240),(-.050,.186,.246),(-.110,.184,.244),(-.165,.174,.230),(-.215,.150,.196)]
schale('Schirm',-82,82,form,'Kunststoff_dunkel')
schale('Fensterrahmen',-33,33,[(-.036,.186,.246),(-.128,.184,.243)],'Gehaeuse_orange',.005,.005)
schale('Schutzglas',-28,28,[(-.047,.186,.246),(-.117,.184,.2435)],'Schweissglas',.003,.0095,.001)
schale('Zierkante',-60,60,[(-.170,.1735,.229),(-.182,.169,.223)],'Gehaeuse_orange',.003,.004,.001)
for x in (-1,1):
    t.box('Visierarm',(x*.187,-.012,-.018),(.008,.030,.062),'Kunststoff_dunkel',.0035)
    t.lathe('Gelenk',[(0,x*.180),(.019,x*.180),(.019,x*.196),(.015,x*.200),(0,x*.200)],'Spiel_Stahl_hell',(0,0,0),'a',36,.0015)

part('Klettermanschette_links',el)
t.lathe('Manschette',[(.026,-.205),(.036,-.205),(.038,-.200),(.036,-.150),(.033,-.146),(.026,-.146)],'Stoff_orange',(0,0,0),'d',40,.002)
t.lathe('Riemen',[(.034,-.184),(.0400,-.184),(.0400,-.170),(.034,-.170)],'Gummi',(0,0,0),'d',40)
t.box('Schnalle',(-.0395,-.177,0),(.008,.020,.022),'Spiel_Messing',.0025)
part('Klettermanschette_rechts',(.215,.76,-.06))
t.lathe('Manschette',[(.026,.052),(.036,.052),(.038,.057),(.036,.104),(.033,.108),(.026,.108)],'Stoff_orange',(0,0,0),'x',40,.002)
t.lathe('Riemen',[(.034,.074),(.0400,.074),(.0400,.088),(.034,.088)],'Gummi',(0,0,0),'x',40)
t.box('Schnalle',(.0395,0,.081),(.008,.022,.020),'Spiel_Messing',.0025)

part('Schwebekiste',(0,.75,1.05))
t.box('Kiste',(0,.030,0),(.470,.240,.340),'Kunststoff_dunkel',.022,5)
for x in (-1,1):
    for z in (-1,1): t.box('Eckschutz',(x*.215,.030,z*.150),(.052,.252,.052),'Gehaeuse_orange',.012,4)
t.box('Deckel',(0,.158,0),(.484,.026,.354),'Gehaeuse_orange',.011,4)
t.sweep('Deckelgriff',[(-.075,.166,0),(-.062,.194,0),(0,.200,0),(.062,.194,0),(.075,.166,0)],.007,.011,'Spiel_Stahl_dunkel',sub=1,n=12)
for z in (-1,1):
    t.box('Leuchtband',(0,.055,z*.1700),(.250,.014,.006),'Glut_blau',.0025)
    for x in (-1,1): t.box('Schloss',(x*.110,.140,z*.176),(.034,.040,.014),'Spiel_Messing',.004)
t.lathe('Schwebeteller',[(0,-.085),(.120,-.085),(.150,-.100),(.156,-.112),(.148,-.124),(.110,-.128),(0,-.128)],'Spiel_Stahl_hell',(0,0,0),'d',72,.003)
t.lathe('Schwebelicht',[(.070,-.1255),(.125,-.1235),(.125,-.1310),(.070,-.1310)],'Glut_blau',(0,0,0),'d',72,.001)
t.lathe('Schwebekern',[(0,-.126),(.040,-.126),(.046,-.134),(.030,-.146),(0,-.150)],'Spiel_Stahl_dunkel',(0,0,0),'d',48,.002)

part('Kaffeebecher',(.55,1.1,0))
t.lathe('Becher',[(0,-.060),(.0290,-.060),(.0300,-.058),(.0385,.050),(0,.050)],'Pappbecher',(0,0,0),'d',56,.001)
t.lathe('Huelle',[(.0300,-.030),(.0335,-.030),(.0375,.025),(.0345,.025)],'Kaffee_Huelle',(0,0,0),'d',56,.0006)
t.lathe('Deckel',[(0,.047),(.0410,.047),(.0420,.050),(.0405,.057),(.0355,.060),(.0345,.068),(.0300,.069),(.0290,.064),(0,.064)],'Kunststoff_dunkel',(0,0,0),'d',56,.0008)

part('Haken',(.80,1.1,0))
t.lathe('Hakenschaft',[(0,.030),(.0110,.030),(.0130,.020),(.0130,-.050),(.0170,-.060),(.0170,-.072),(0,-.076)],'Spiel_Stahl_dunkel',(0,0,0),'d',36)
t.lathe('Hakenring',[(.0125,.000),(.0165,.000),(.0165,.014),(.0125,.014)],'Glut_orange',(0,0,0),'d',36,.001)
for i in range(4):
    w=math.tau*i/4; c,s=math.cos(w),math.sin(w)
    t.sweep('Kralle',[(c*.008,-.060,s*.008),(c*.030,-.082,s*.030),(c*.060,-.076,s*.060),(c*.074,-.045,s*.074),(c*.068,-.018,s*.068)],.0062,.0075,'Spiel_Stahl_hell',side=(-s,0,c),sub=1,n=12,flare=lambda u:1.1-.75*u)
part('Seilrolle',(1.05,1.6,0))
for z in (-1,1):
    t.lathe('Rolle',[(0,-.012),(.0300,-.012),(.0300,-.008),(.0220,-.002),(.0220,.002),(.0300,.008),(.0300,.012),(0,.012)],'Spiel_Messing',(0,.0230,z*.045),'a',48,.001)
    t.lathe('Achse',[(0,-.024),(.007,-.024),(.007,.024),(0,.024)],'Spiel_Stahl_hell',(0,.0230,z*.045),'a',24)
for x in (-1,1): t.box('Wange',(x*.0190,.004,0),(.007,.092,.150),'Gehaeuse_orange',.003,3)
for x in (-1,1): t.sweep('Griffarm',[(x*.018,-.030,0),(x*.050,-.085,0),(x*.090,-.140,0),(x*.120,-.180,0)],.0085,.0085,'Spiel_Stahl_dunkel',e=2,sub=1,n=12)
t.lathe('Griffstange',[(0,-.175),(.013,-.175),(.016,-.170),(.016,.170),(.013,.175),(0,.175)],'Gummi',(0,-.185,0),'a',36)

part('Kletterfuss',an)
t.lathe('Saugteller',[(0,-.012),(.030,-.012),(.052,-.026),(.066,-.040),(.062,-.042),(.044,-.030),(0,-.024)],'Gummi',(0,0,-.030),'d',56,.001)
t.lathe('Saugring',[(.036,-.012),(.044,-.016),(.050,-.010),(.042,-.004),(.034,-.004)],'Gehaeuse_orange',(0,0,-.030),'d',56,.001)
part('Fussduese',an)      # Helfer-Robos: zwei Duesen neben dem Knoechel, Flammen bei (+-0,052, -0,045, 0,030)
for x in (-1,1):
    c=(x*.052,0,.030)
    t.lathe('Duesenmantel',[(.012,-.046),(.019,-.046),(.022,-.036),(.021,.004),(.015,.018),(0,.020)],'Spiel_Stahl_dunkel',c,'d',40,.002)
    t.lathe('Duesenlicht',[(0,-.040),(.0135,-.040),(.0135,-.036),(0,-.036)],'Glut_blau',c,'d',32,.0004)
t.box('Duesenbuegel',(0,.002,.046),(.110,.014,.012),'Gehaeuse_orange',.004)
part('Schwebemodul',hip)
for x in (-1,1):
    c=(x*.205,-.010,.020)
    t.box('Modulhalter',(x*.150,-.005,.020),(.090,.026,.030),'Spiel_Stahl_dunkel',.006)
    t.lathe('Schwebemantel',[(.040,-.034),(.062,-.034),(.068,-.024),(.068,.022),(.062,.032),(.040,.032)],'Gehaeuse_weiss',c,'d',64,.003)
    t.lathe('Schwebelicht',[(0,-.030),(.041,-.030),(.041,-.022),(0,-.022)],'Glut_blau',c,'d',56,.001)
    for i in range(6):
        w=math.tau*i/6; t.box('Rotorblatt',(c[0]+math.cos(w)*.021,c[1]+.010,c[2]+math.sin(w)*.021),(.018 if i%3==0 else .012,.005,.012),'Spiel_Stahl_hell',.002)

part('Schubkarre',(1.6,0,0))      # Ursprung am Boden unter den Griffen, faehrt nach -z
def tub(y,hw,z0,z1): return [(-hw,y,z0),(hw,y,z0),(hw,y,z1),(-hw,y,z1)]
o_=tub(.36,.17,-.42,-.86)+tub(.66,.31,-.24,-1.10); i_=tub(.375,.155,-.435,-.845)+tub(.662,.295,-.257,-1.083)
vs=[t.P(p) for p in o_+i_]; q=lambda a,b:[(a+j,a+(j+1)%4,b+(j+1)%4,b+j) for j in range(4)]
t.add('Wanne',vs,[(0,1,2,3)]+q(0,4)+q(4,12)+q(8,12)+[(8,9,10,11)],'Gehaeuse_orange',bevel=.006,seg=3)
rim=tub(.664,.306,-.246,-1.094); t.sweep('Wannenrand',[rim[0],rim[1]],.011,.011,'Spiel_Stahl_dunkel',e=2,side=(0,1,0),sub=0,n=14,steps=1)
for a,b in ((1,2),(2,3),(3,0)): t.sweep('Wannenrand',[rim[a],rim[b]],.011,.011,'Spiel_Stahl_dunkel',e=2,side=(0,1,0),sub=0,n=14,steps=1)
for x in (-1,1):
    t.sweep('Holm',[(x*.260,.800,.08),(x*.260,.780,-.06),(x*.240,.560,-.30),(x*.170,.335,-.55),(x*.100,.260,-.95),(x*.070,.200,-1.14)],.0150,.0150,'Spiel_Stahl_dunkel',e=2,side=(1,0,0),sub=1,n=14)
    t.lathe('Holmgriff',[(0,-.075),(.018,-.075),(.022,-.068),(.022,.062),(.018,.070),(0,.070)],'Gummi',(x*.260,.795,.03),'x',32,.002)
    t.sweep('Stuetze',[(x*.185,.350,-.44),(x*.200,.170,-.42),(x*.200,.020,-.40),(x*.200,.012,-.50)],.0130,.0130,'Spiel_Stahl_dunkel',e=2,side=(1,0,0),sub=1,n=14)
part('Schubkarrenrad',(1.6,.20,-1.14))
t.lathe('Reifen',[(.120,-.040),(.165,-.044),(.190,-.030),(.198,0),(.190,.030),(.165,.044),(.120,.040)],'Gummi',(0,0,0),'a',64,.004)
t.lathe('Felge',[(0,-.050),(.030,-.050),(.034,-.030),(.110,-.030),(.126,-.036),(.126,.036),(.110,.030),(.034,.030),(.030,.050),(0,.050)],'Gehaeuse_weiss',(0,0,0),'a',56,.002)
for i in range(5):
    w=math.tau*i/5; t.box('Speiche',(0,math.cos(w)*.075,math.sin(w)*.075),(.068,.020,.020),'Spiel_Stahl_dunkel',.004)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=out,compress=True); print('OK',len(t.objs))
