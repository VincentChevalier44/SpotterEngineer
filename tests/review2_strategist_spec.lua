-- Deuxième revue du stratège (16/11/2026) : appels « box » sous neutralisation, overcut au tour d'arrêt, « box » engagé
-- tenu, voiture derrière qui rentre (réglages par défaut), composé du prochain arrêt, tour d'arrêt commun, changement de
-- pneus à faible usure, tours restants sans plan. Un test par correctif.
local SD=require('src/stratdata')
local St=require('src/strategist')
local Engineer=require('src/engineer')
local Position=require('src/position')
local Timing=require('src/timing')
local Voice=require('src/voice')
local Say=require('src/say')
local Config=require('src/config')
local Helpers=require('tests/helpers')
local check=Helpers.check
local T={}
-- Radio factice : tout ce qui est dit finit dans v.log (aucun clip, aucun délai entre deux annonces).
local function radio()
 local v=Voice.new({play=function() return {} end,playing=function() return false end,stop=function() end})
 v.repeatGap=0; v.infoGap=0; v.quiet=0
 return v,Say.new(v,{},'vox','FR',nil)
end
local function said(v,key)
 local n=0
 for _,q in ipairs(v.log) do if q.key==key then n=n+1 end end
 for _,q in ipairs(v.queue) do if q.key==key then n=n+1 end end
 return n
end
-- Textes dits ou en file, dans l'ordre (clé:texte).
local function order(v)
 local out={}
 for _,q in ipairs(v.log) do out[#out+1]=q.key..':'..q.text end
 for _,q in ipairs(v.queue) do out[#out+1]='Q '..q.key..':'..q.text end
 return out
end
local function tyre(vkm) return {core=85,inner=85,mid=85,outer=85,opt=85,vkm=vkm or 0,flat=0,blister=0,grain=0,blown=false,wear=1} end
-- Course complète sur les vrais modules (chronométrage, stratège) : le joueur (voiture 0) et des rivaux tournent en
-- lap s au tour, 2,5 L par tour, 0,5 km virtuel par tour ; step(n) avance de n secondes.
local function world(opts)
 opts=opts or {}
 local v,sayer=radio()
 local lap=opts.lap or 100
 local F={isRace=true,started=true,finishedSession=false,player=0,count=1+#(opts.rivals or {}),cars={},clock=0,session=2,
  laps=opts.laps or 30,timed=false,timeLeft=0,additional=false,
  fuelRate=1,road=30,ambient=22,trackLength=4000,rainComing=false,rain=0,grip=1,wetness=0,transition=0,windKmh=0,windX=0,windZ=0,
  me={tyres={tyre(),tyre(),tyre(),tyre()},brakes={0,0,0,0},damage={0,0,0,0,0},fuel=opts.fuel or 60,maxFuel=100,fuelPerLapAC=2.5,fuelMaps=1,
   hasBias=false,brake=0,sector=0,lapValid=true,kers=false,p2p=0,drsPresent=false}}
 local function car(i,spline,position) return {index=i,valid=true,laps=0,spline=spline,position=position,pitlane=false,kmh=150,lastMs=0,bestMs=0,
  finished=false,retired=false,lookX=0,lookZ=1} end
 F.cars[0]=car(0,0.5,1+#(opts.rivals or {}))
 for k,r in ipairs(opts.rivals or {}) do F.cars[k]=car(k,r.spline,k) end
 local cfg=Config.defaults()
 for k,x in pairs(opts.cfg or {}) do cfg[k]=x end
 local ctx={F=F,cfg=cfg,say=sayer,voice=v,timing=Timing.new(),link={d=opts.d},now=0,real=0}
 local w={F=F,ctx=ctx,voice=v,me=F.cars[0],engineer=Engineer.new()}
 w.t=w.engineer.strategist
 function w.step(seconds)
  for _=1,seconds do
   F.clock=F.clock+1; ctx.now=F.clock; ctx.real=F.clock
   for i=0,F.count-1 do
    local c=F.cars[i]
    if not c.pitlane then
     c.spline=c.spline+1/lap
     if c.spline>=1 then c.spline=c.spline-1; c.laps=c.laps+1; c.lastMs=lap*1000; c.bestMs=lap*1000 end
    end
    Timing.update(ctx.timing,i,c.spline,c.laps,F.clock,c.valid,c.pitlane)
    Timing.lap(ctx.timing,i,c.lastMs/1000,c.laps)
   end
   if not w.me.pitlane then
    F.me.fuel=F.me.fuel-2.5/lap
    for k=1,4 do F.me.tyres[k].vkm=F.me.tyres[k].vkm+0.5/lap end
   end
   St.step(w.t,ctx)
   Voice.step(v,ctx.real)
  end
 end
 return w
end
-- Stratège seul (sans course simulée) : plan, duel et liaison posés par le test.
local function bare(laps,spline,d)
 local v,sayer=radio()
 local F={isRace=true,player=0,clock=0,cars={[0]={laps=laps,spline=spline,pitlane=false,valid=true,finished=false}}}
 local ctx={F=F,cfg=Config.defaults(),say=sayer,voice=v,link={d=d},now=0,real=0}
 local t=St.new(); t.ready=true; t.data={tyreAge=0,clean={},records={}}
 return t,ctx,v,F
end
-- 1. Neutralisation à 65 % de l'avant-dernier tour : « box ce tour-ci » seul, jamais suivi de « box au prochain tour »
-- (dit dans la même image, il passait après et restait la dernière consigne).
function T.neutral_box_not_followed_by_box_next_lap()
 local t,ctx,v=bare(9,0.65,{neutral=true,pitsClosed=false,neutralFor=1})
 t.model={pitLane=22}
 t.plan={ok=true,optimal=11,cost=1000,costs={1003,1000}}
 St.boxCalls(t,ctx)
 for k=1,20 do Voice.step(v,k*0.5) end
 local o=table.concat(order(v),' || ')
 check(said(v,'boxNeutral')==1 and said(v,'box')==0,'neutral box only: '..o)
 check(t.boxLap==10,'box engaged for this lap: '..tostring(t.boxLap))
end
-- 1 bis. « Box au prochain tour » encore en file (image précédente) quand la neutralisation décide l'arrêt : retiré.
function T.neutral_box_drops_queued_box_next_lap()
 local d={neutral=false,pitsClosed=false,neutralFor=0}
 local t,ctx,v,F=bare(9,0.61,d)
 t.model={pitLane=22}
 t.plan={ok=true,optimal=11,cost=1000,costs={1003,1000}}
 St.boxCalls(t,ctx)
 check(Voice.pending(v,'box'),'box next lap queued')
 d.neutral=true; d.neutralFor=1; F.cars[0].spline=0.65
 St.boxCalls(t,ctx)
 for k=1,20 do Voice.step(v,k*0.5) end
 local o=table.concat(order(v),' || ')
 check(said(v,'box')==0 and said(v,'boxNeutral')==1,'queued box next lap dropped: '..o)
end
-- 2. Tour optimal = tour en cours (le plan a bougé à la ligne) : « box ce tour-ci », jamais « on reste dehors » au même
-- tour ; overcut et couverture non publiés non plus (SpotterEngineer.strategy).
function T.no_overcut_on_the_stop_lap()
 local t,ctx,v,F=bare(10,0.01,{neutral=false,pitsClosed=false})
 ctx.now=1000; ctx.real=1000
 t.plan={ok=true,optimal=11,window={11,13},cost=1000,costs={1000,1001}}
 t.announcedWindow={11,13,11}; t.windowAt=990
 t.duel={overcut=true,ahead={index=1}}
 St.announce(t,ctx,true)
 check(St.strategy(t,ctx,true):find('mode=none',1,true),'overcut not published on the stop lap: '..St.strategy(t,ctx,true))
 F.cars[0].spline=0.2
 St.boxCalls(t,ctx)
 for k=1,30 do Voice.step(v,1000+k*0.5) end
 local o=table.concat(order(v),' || ')
 check(said(v,'duel')==0 and said(v,'box')==1,'box only: '..o)
 -- Menace de la voiture derrière au tour d'arrêt : ni « pousse » ni cover publié.
 t,ctx,v=bare(10,0.01,{neutral=false,pitsClosed=false})
 t.plan={ok=true,optimal=11,window={11,13},cost=1000,costs={1000,1001}}
 t.announcedWindow={11,13,11}; t.windowAt=-1
 t.duel={threat=true,behind={index=2}}
 St.announce(t,ctx,true)
 check(said(v,'duel')==0,'no threat call on the stop lap')
 check(St.strategy(t,ctx,true):find('mode=none',1,true),'cover not published on the stop lap')
 -- Arrêt deux tours plus tard : l'overcut est dit et publié comme avant.
 t,ctx,v=bare(10,0.01,{neutral=false,pitsClosed=false})
 t.plan={ok=true,optimal=12,window={11,13},cost=1000,costs={1001,1000}}
 t.announcedWindow={11,13,12}; t.windowAt=-1
 t.duel={overcut=true,ahead={index=1}}
 St.announce(t,ctx,true)
 check(said(v,'duel')==1,'overcut said when the stop is later')
 check(St.strategy(t,ctx,true):find('mode=overcut',1,true) and St.strategy(t,ctx,true):find('lap=12',1,true),'overcut published: '..St.strategy(t,ctx,true))
end
-- 3. « Box au prochain tour » dit, puis un recalcul sans arrêt : le « box » engagé est tenu (« box ce tour-ci » dit au
-- tour L, plan publié boxnow), jamais un plan publié boxnow sans appel à la radio.
function T.committed_box_kept_when_the_plan_drops_the_stop()
 local t,ctx,v,F=bare(9,0.65,{neutral=false,pitsClosed=false})
 F.clock=100; ctx.now=100; ctx.real=100
 t.plan={ok=true,optimal=11,window={10,12},cost=1000,costs={1000,1001}}
 St.boxCalls(t,ctx)
 for k=1,10 do Voice.step(v,100+k) end
 check(t.boxLap==11 and said(v,'box')==1,'box next lap said and engaged')
 t.plan={ok=true,optimal=nil,cost=900,costs={}}
 F.cars[0].laps=10; F.cars[0].spline=0.3; F.clock=200; ctx.now=200; ctx.real=200
 St.boxCalls(t,ctx)
 local pp=St.pitplan(t,ctx,true)
 for k=1,30 do Voice.step(v,200+k) end
 local o=table.concat(order(v),' || ')
 check(said(v,'box')==2 and o:find('ce tour-ci',1,true),'box this lap said: '..o)
 check(pp:find('lap=11',1,true) and pp:find('state=boxnow',1,true),'published plan follows the radio: '..pp)
 -- Arrêt fait (voie des stands) : engagement libéré, plus rien.
 F.cars[0].pitlane=true; t.boxLap=false
 F.cars[0].pitlane=false; F.cars[0].laps=11; F.cars[0].spline=0.2
 St.boxCalls(t,ctx)
 check(said(v,'box')==2 and not t.boxLap,'no box without a stop or an engaged box')
end
-- 4. Réglages par défaut (stratégie commentée) : la voiture derrière rentre, la couverture ne vaut pas : « il rentre »
-- dit, puis sa sortie (devant ou derrière, écart).
function T.behind_pitting_with_default_settings()
 local w=world({laps=30,fuel=30,rivals={{spline=0.47}}})
 check(w.ctx.cfg.strategyTalk and w.ctx.cfg.rivalPitVoice,'defaults: strategy talk and rival pit voice on')
 w.F.cars[0].position=1; w.F.cars[1].position=2
 w.step(260)
 w.F.cars[1].pitlane=true; w.step(20)
 check(said(w.voice,'rivalPitted')==1,'car behind pitting said: '..table.concat(order(w.voice),' || '))
 w.F.cars[1].pitlane=false; w.step(2)
 check(said(w.voice,'rivalOut')==1,'car behind out: '..table.concat(order(w.voice),' || '))
end
-- 5. Composé du prochain arrêt : un plan qui hésite d'un tour à l'autre ne le redit pas à chaque tour, ni juste après
-- la fenêtre ; un composé qui change et tient est dit une fois.
local function tyreSetup()
 local t,ctx,v,F=bare(5,0.05,nil)
 t.car={compounds={[0]={short='M',long='Medium'},[1]={short='H',long='Hard'}},compoundCount=2}
 return t,ctx,v,F
end
local function lapAnnounce(t,ctx,v,F,lap,tyreId,window,optimal)
 F.cars[0].laps=lap; ctx.now=(lap-5)*100; ctx.real=ctx.now
 t.plan={ok=true,optimal=optimal or 20,window=window or {18,22},compounds=tyreId~=nil or nil,tyres={tyreId}}
 St.announce(t,ctx,true)
 Voice.step(v,ctx.real)
end
function T.tyre_plan_not_repeated_by_a_hesitating_plan()
 local t,ctx,v,F=tyreSetup()
 for lap=5,12 do lapAnnounce(t,ctx,v,F,lap,lap%2) end
 check(said(v,'window')==1 and said(v,'tyrePlan')==0,'flip each lap: window '..said(v,'window')..', tyre plan '..said(v,'tyrePlan'))
 -- Juste après la fenêtre (5 s), le composé change : rien.
 t,ctx,v,F=tyreSetup()
 lapAnnounce(t,ctx,v,F,5,0)
 ctx.now=5; ctx.real=5
 t.plan={ok=true,optimal=20,window={18,22},compounds=true,tyres={1}}
 St.announce(t,ctx,false)
 check(said(v,'tyrePlan')==0,'no tyre call right after the window')
end
function T.tyre_plan_said_once_when_it_holds()
 local t,ctx,v,F=tyreSetup()
 lapAnnounce(t,ctx,v,F,5,0)
 for lap=6,12 do lapAnnounce(t,ctx,v,F,lap,1) end
 check(said(v,'tyrePlan')==1,'new compound said once: '..said(v,'tyrePlan'))
 check(table.concat(order(v),' || '):find('durs',1,true),'hard said: '..table.concat(order(v),' || '))
 -- Fenêtre redite sans composé (le plan n'en choisit plus) : le composé qui revient ensuite est redit.
 t,ctx,v,F=tyreSetup()
 lapAnnounce(t,ctx,v,F,5,0)
 lapAnnounce(t,ctx,v,F,6,nil,{16,22},18)
 check(said(v,'window')==2 and t.announcedTyre==nil,'window again without compound')
 for lap=7,9 do lapAnnounce(t,ctx,v,F,lap,0,{16,22},18) end
 check(said(v,'tyrePlan')==1,'compound back: said again ('..said(v,'tyrePlan')..')')
end
-- 6. Tour d'arrêt commun : « box » engagé, sinon tour optimal du plan prêt, sinon nil.
function T.stop_lap_helper()
 local t=St.new()
 check(St.stopLap(t)==nil,'no plan: nil')
 t.plan={ok=true,optimal=nil}
 check(St.stopLap(t)==nil,'no stop planned: nil')
 t.plan={ok=true,optimal=14}
 check(St.stopLap(t)==14,'optimal lap')
 t.boxLap=13
 check(St.stopLap(t)==13,'engaged box wins')
 t.boxLap=false; t.plan.ok=false
 check(St.stopLap(t)==nil,'failed plan: nil')
end
-- 7. Pneus changés à faible usure (moins de 0,3 km virtuel au relais) : vus dans la voie des stands (km revenus, ou
-- composé changé sans usure) ; hors de la voie, comme avant.
-- joined : l'app démarre voiture déjà en route (premier tour jamais compté) ; depuis la grille, voir
-- tests du 21 décembre 2026 (le premier tour compte).
local function sample(laps,km,pit,compound,now)
 return {now=now,laps=laps,lapTime=100,fuel=50,kmF=km,kmR=km,pit=pit,road=30,ambient=22,neutral=false,valid=true,compound=compound,
  joined=true}
end
function T.tyre_change_seen_with_low_wear()
 local d=SD.new()
 local now=0
 for lap=0,5 do now=now+100; SD.update(d,sample(lap,lap*0.04,false,0,now)) end
 -- Premier tour pris en route : jamais mesuré (4 tours comptés).
 check(d.tyreAge==4,'age 4 laps: '..d.tyreAge)
 -- 0,2 km -> 0,19 hors des stands (bruit, ou rien) : âge gardé.
 SD.update(d,sample(5,0.19,false,0,now+1))
 check(d.tyreAge==4,'small drop on track: no change')
 -- Arrêt : km revenus à zéro (chute de 0,19 km, sous l'ancien seuil de 0,3).
 SD.update(d,sample(5,0.19,true,0,now+2))
 SD.update(d,sample(5,0,true,0,now+3))
 check(d.tyreAge==0,'low wear tyre change in the pits: '..d.tyreAge)
 -- Aucune usure : composé changé dans la voie.
 d=SD.new(); now=0
 for lap=0,4 do now=now+100; SD.update(d,sample(lap,0,false,0,now)) end
 check(d.tyreAge==3,'age 3')
 SD.update(d,sample(4,0,true,0,now+1))
 check(d.tyreAge==3,'pit lane, same tyres: kept')
 SD.update(d,sample(4,0,true,1,now+2))
 check(d.tyreAge==0,'compound changed in the pits: '..d.tyreAge)
end
-- 8. Tours restants sans plan : ceux du stratège (pilote attardé d'un tour : 29 tours sur 30), plus le nombre de tours
-- de la séance.
function T.laps_left_without_plan_uses_strategist_total()
 local F={timed=false,laps=30,timeLeft=0,count=2,player=0,cars={[0]={valid=true,position=2,laps=10,spline=0.5},[1]={valid=true,position=1,laps=11,spline=0.5}}}
 local me=F.cars[0]
 local t=St.new()
 check(Position.lapsLeft(F,me,nil)==20,'session laps without the strategist (as before)')
 check(Position.lapsLeft(F,me,nil,t)==19,'lapped by the leader: '..tostring(Position.lapsLeft(F,me,nil,t)))
 check(Position.lapsLeft(F,me,{total=25},t)==15,'plan total wins')
 check(Position.lastLap(F,me,nil,nil,t)==false,'not the last lap')
end
-- Deuxième tour de relecture (16/11/2026).
-- Composé dit avec « box au prochain tour » figé jusqu'à l'arrêt ; « box » engagé sans arrêt au plan : état done à
-- l'entrée dans la voie.
function T.committed_box_freezes_compound_and_ends_done()
 local t,ctx,v,F=bare(9,0.65,{neutral=false,pitsClosed=false})
 t.car={compounds={[0]={short='M',long='Medium'},[1]={short='H',long='Hard'}},compoundCount=2}
 F.clock=100; ctx.now=100; ctx.real=100
 t.plan={ok=true,optimal=11,window={10,12},cost=1000,costs={1000,1001},compounds=true,tyres={1}}
 St.boxCalls(t,ctx)
 check(t.boxLap==11 and St.nextTyre(t)==1,'box next lap on the hards')
 t.plan={ok=true,optimal=11,window={10,12},cost=990,costs={990,991},compounds=true,tyres={0}}
 F.cars[0].laps=10; F.cars[0].spline=0.3
 local pp=St.pitplan(t,ctx,true)
 check(pp:find('compound=H',1,true),'published compound stays the one said: '..pp)
 t.plan={ok=true,optimal=nil,cost=900,costs={}}
 F.cars[0].pitlane=true
 St.laneSeen(t,F.cars[0])
 pp=St.pitplan(t,ctx,true)
 check(pp:find('state=done',1,true),'stop made for the committed box: done: '..pp)
end
-- Arrêt obligatoire devenu impossible : jamais « plus d'arrêt prévu » (AdvancedIA le rappelle encore).
function T.no_more_stops_not_said_when_mandatory_lost()
 local t,ctx,v,F=bare(19,0.3,{neutral=false,pitsClosed=false})
 t.hadStop=true
 t.plan={ok=true,optimal=nil,cost=900,costs={},mandatoryLost=true}
 St.announce(t,ctx,true)
 for k=1,30 do Voice.step(v,100+k) end
 check(said(v,'noMore')==0,"no « plus d'arrêt prévu »")
end
return T
