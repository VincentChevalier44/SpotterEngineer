-- Contrats publics des modules de télémétrie, sans CSP.
local Link=require('src/link')
local Side=require('src/side')
local Markers=require('src/markers')
local Plan=require('src/plan_layout')
local Layout=require('src/bridge_layout')
local checks=0
local function check(x,msg) assert(x,msg); checks=checks+1 end

local h={heartbeat=11,bridgeVersion=Layout.version,release='Beta 2.1.0'}
local data={enabled=true,ready=true,cars={[1]={valid=true}}}
local plan={planVersion=Plan.version,serial=1,cars={[1]={valid=true}}}
local link=Link.new(true,true,h.release)
local function frame(wall,elapsed)
 h.heartbeat=h.heartbeat+1
 return Link.step(link,h,data,wall,plan,elapsed)
end
frame(1,0)
check(not Link.connected(link) and link.plan==nil,'le premier battement ne suffit pas')
check(frame(2,1) and Link.connected(link) and Link.plan(link,1)==plan.cars[1],'plan vivant')
data.paused=true
check(frame(3,1) and link.reason=='paused','mise en pause')
check(not frame(32,1) and Link.plan(link,1),'le plan ne vieillit pas pendant la pause')
data.paused=false;data.replay=true
check(frame(33,1) and link.reason=='replay','raison différente dans un même état')
data.replay=false
frame(34,2+Link.planStale)
check(Link.connected(link) and Link.plan(link,1)==nil,'un plan figé ne coupe pas la direction de course')
plan.serial=2
frame(35,3+Link.planStale)
check(Link.plan(link,1)==plan.cars[1],'retour du plan')
plan.planVersion=Plan.version+1
frame(36,4+Link.planStale)
check(link.plan==nil and link.d==data,'incompatibilité limitée au plan')
h.bridgeVersion=Layout.version+1
check(frame(37,5+Link.planStale) and link.state=='version' and not Link.car(link,1),'pont incompatible')
h.bridgeVersion=Layout.version
check(frame(38,6+Link.planStale) and Link.connected(link),'retour du pont')
Link.step(link,h,data,38+Link.stale+.1,nil,8+Link.planStale)
check(not link.d and not link.cars,'expiration du battement')

local side=Side.new()
local text='v=1;blue=lap;stage=advise;car=8;gap=1;closing=3;count=1'
Side.feed(side,'traffic',nil,0)
Side.feed(side,'traffic',text,1)
check(Side.get(side,'traffic').car==8,'valeur valide')
Side.feed(side,'traffic','v=1;blue=lap',2)
check(not Side.get(side,'traffic') and not Side.age(side,'traffic'),'message incomplet')
Side.feed(side,'traffic',text,3)
Side.feed(side,'traffic',nil,4)
check(not Side.get(side,'traffic'),'canal disparu')
Side.feed(side,'traffic',text,5)
Side.reset(side)
Side.feed(side,'traffic',text,6)
check(not Side.get(side,'traffic'),'aucun ancien message à la première lecture')

local m=Markers.new()
local track={trackKey='aaa',recall=function()return 'v=1;key=aaa;serial=1;count=1;m=0.15:narrow' end}
Markers.read(m,track,1)
check(m.key=='aaa' and #m.list==1,'repère de la première piste')
Markers.reset(m)
track.trackKey='bbb';track.recall=function()return nil end
Markers.read(m,track,2)
check(not m.key and not m.fileKey and not m.fileList and not m.serial and #m.list==0,'aucun virage hérité')
track.recall=function()return 'v=1;key=bbb;serial=1;count=1;m=0.20:narrow' end
Markers.read(m,track,2+Markers.READ+.1)
check(m.key=='bbb' and #m.list==1 and m.list[1].pos==.2,'même numéro de série sur une autre piste')

-- AILineStudio 2.0 (dossier WHK_AILineStudio, NAME « WHK AI LineStudio ») et clé des tracés de CM avec espaces.
check(Markers.installed('[ABOUT]\r\nNAME = WHK AI LineStudio\r\nVERSION = 2.0.1\r\n'),'nom de la 2.0')
check(Markers.installed('[ABOUT]\nNAME=AILineStudio\n'),'ancien nom')
check(not Markers.installed('NAME = WHK AI LineStudio Pro') and not Markers.installed('NAME = SuperHUD')
 and not Markers.installed(nil),'autre app')
ac=ac or {}
local Port=require('src/port')
local companion,seen=Port.companionManifest,{}
Port.companionManifest=function(f) seen[#seen+1]=f; return f=='WHK_AILineStudio' and 'NAME = WHK AI LineStudio' or nil end
check(Markers.installed(Port.aiLineStudioManifest()) and seen[1]=='WHK_AILineStudio','nouveau dossier cherché d\'abord')
Port.companionManifest=function(f) return f=='AILineStudio' and 'NAME=AILineStudio' or nil end
check(Markers.installed(Port.aiLineStudioManifest()),'ancien dossier')
Port.companionManifest=function() return nil end
check(Port.aiLineStudioManifest()==nil,'aucun dossier')
Port.companionManifest=companion
check(Port.trackKeyOf('ks_nordschleife','AE NordTouristBTGB')=='ks_nordschleife__-sp-AE_sNordTouristBTGB','tracé avec espaces')
check(Port.trackKeyOf('imola','')=='imola' and Port.trackKeyOf('imola',nil)=='imola','sans tracé')
check(Port.trackKeyOf('ks_nordschleife','touristenfahrten')=='ks_nordschleife__touristenfahrten','tracé simple')
check(Port.trackKeyOf('t','a_b c')=='t__-sp-a__b_sc','« _ » doublé')
check(Port.trackKeyOf('t','-sp-x_y')=='t__-sp--sp-x__y','tracé qui commence par -sp-')
check(not Port.trackKeyOf('t',' a') and not Port.trackKeyOf('t','a ') and not Port.trackKeyOf('t','a.b c'),'bord ou point')
check(not Port.trackKeyOf('my track','x') and not Port.trackKeyOf(('t'):rep(90),'layout one'),'circuit, longueur')
print('links: '..checks..' checks passed')
