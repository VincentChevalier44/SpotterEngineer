-- Audit complet du 14/12/2026 (Beta 2.3.2) : un test par correctif, chacun reproduit le cas de l'audit (faux avant le
-- correctif) et son cas témoin.
local Voice=require('src/voice')
local Say=require('src/say')
local Catalog=require('src/catalog')
local Config=require('src/config')
local Layout=require('src/bridge_layout')
local Timing=require('src/timing')
local Spotter=require('src/spotter')
local Emergency=require('src/emergency')
local check=require('tests/helpers').check
local T={}
local function bridge(over)
 local d={}
 for _,f in ipairs(Layout.fields) do if f[2]=='bool' then d[f[1]]=false elseif f[2]=='string' then d[f[1]]='' else d[f[1]]=0 end end
 d.serial=1; d.standing='none'; d.giveBack=-1; d.slowCar=-1; d.playerStintFor=-1; d.panelDecided='none'
 for k,v in pairs(over or {}) do d[k]=v end
 return d
end
-- Radio anglaise dont chaque clip dure 1 s sur l'horloge clock.t.
local function radio()
 local clock={t=0}
 local port={play=function(p) return {p=p,at=clock.t} end,playing=function(h) return clock.t-h.at<1.0 end,stop=function() end}
 local v=Voice.new(port)
 local files={}; Catalog.eachFile(function(rel) files[rel]=true end)
 return v,Say.new(v,files,'vox','EN'),clock
end
-- Joueur et une voiture (indice 1), piste de 4000 m ; radio à clips de 1 s.
local function scene(opts)
 opts=opts or {}
 local v,s,clock=radio()
 local F={cars={},count=2,player=0,isRace=true,trackLength=4000,pitSpeed=80,started=true,laps=20,focus=-1,
  me={damage={0,0,0,0,0},susp={0,0,0,0},hit=-1,tyres={{blown=false},{blown=false},{blown=false},{blown=false}},wheelsOut=0,cuts=0,lapValid=true,brake=0,yaw=0},
  view={ok=false,tyres={{core=0},{core=0},{core=0},{core=0}},brakes={0,0,0,0}}}
 F.cars[0]={valid=true,x=0,y=0,z=0,lookX=0,lookZ=1,kmh=opts.kmh or 200,spline=0.5,laps=5,position=3,pitlane=false,name='Moi',len=4.7,hit=-1,retired=false}
 F.cars[1]={valid=true,x=opts.x or 2.5,y=0,z=0,lookX=0,lookZ=1,kmh=200,spline=opts.spline or 0.5,laps=5,position=2,pitlane=false,name='B',len=4.7,hit=-1,retired=false}
 local cfg=Config.defaults(); cfg.gaps=false; cfg.anticipation=false
 local ctx={F=F,link={state='connected',d=bridge(opts.d),cars={},remoteRelease='2.0.0'},say=s,voice=v,cfg=cfg,timing=Timing.new(),now=0,real=0}
 return ctx,v,clock
end
local function spoken(v,key) local n=0; for _,e in ipairs(v.log) do if e.key==key and e.spoken then n=n+1 end end return n end
local function lastAt(v,key) local t; for _,e in ipairs(v.log) do if e.key==key and e.spoken then t=e.at end end return t end

-- 1. Voiture à côté qui recule un instant (9 m, au-delà de la marge « daylight ») pendant un jaune (« dégagé » en file derrière le jaune) puis revient : le
-- « dégagé » n'est jamais dit après le nouveau « voiture à gauche ». Témoin : elle part vraiment, « dégagé » est dit.
function T.no_stale_clear_after_the_car_comes_back()
 local function run(back)
  local ctx,v,clock=scene()
  local s=Spotter.new()
  local t=0
  local function go(dur,fn) for _=1,math.floor(dur/0.02+0.5) do t=t+0.02; clock.t=t; ctx.now=t; ctx.real=t; ctx.link.d.serial=ctx.link.d.serial+1; if fn then fn() end; Spotter.step(s,ctx); Voice.step(v,t) end end
  go(2.1)
  ctx.link.d.zone=true; go(0.05)
  ctx.F.cars[1].z=-9; go(0.62)
  ctx.F.cars[1].z=back and -1 or -30; go(3)
  return v
 end
 local v=run(true)
 check(spoken(v,'side:left')==2,'car left said twice: '..spoken(v,'side:left'))
 local clear=lastAt(v,'side:clear')
 check(clear==nil or clear<lastAt(v,'side:left'),'no clear after the car came back: '..tostring(clear))
 local w=run(false)
 check(spoken(w,'side:clear')==1,'control: the car really dropped back, clear said')
end

-- 2. Arrêté sur la piste : une voiture passe (« vas-y »), une 2e arrive 1,5 s après : « attends » est dit (il partageait
-- la clé et le délai de 4 s du « vas-y » et était refusé en silence, compté comme dit).
function T.second_car_after_go_gets_its_wait()
 local ctx,v,clock=scene({kmh=0,spline=0.9,x=0})
 local em=Emergency.new(); em.moved=true
 local t,goAt=0,nil
 for _=1,200 do
  t=t+0.1; clock.t=t; ctx.now=t; ctx.real=t
  local A=t<=2.5
  local B=goAt and t>=goAt+1.5 and t<goAt+6
  ctx.F.cars[1].spline=(A or B) and 0.5-150/4000 or 0.9
  Emergency.step(em,ctx,0.1); Voice.step(v,t)
  for _,e in ipairs(v.log) do if not goAt and e.text:find('go now',1,true) then goAt=e.at end end
 end
 local seq={}
 for _,e in ipairs(v.log) do if e.key=='stranded' then seq[#seq+1]=e.text end end
 local afterGo=false
 for _,e in ipairs(v.log) do if e.key=='stranded' and goAt and e.at>goAt and e.text:find('wait',1,true) then afterGo=true end end
 check(goAt~=nil,'first go said')
 check(afterGo,'wait said for the second car: '..table.concat(seq,' / '))
end

-- 3. « Box, box » de l'ingénieur (priorité 2) en cours : un jaune et « voiture qui arrive » (spotter, priorité 2) le
-- coupent tout de suite ; le « box » est redit ensuite. Témoin : une information du spotter (priorité 3) attend.
function T.spotter_safety_cuts_an_engineer_box_call()
 local v,s,clock=radio()
 local played={}
 local play=v.port.play
 v.port.play=function(p,...) played[#played+1]=p; return play(p,...) end
 Say.say(s,'engineer','box',2,{'undercutGo','boxThisLap'},0,{ttl=15}); Voice.step(v,0)
 for k=1,400 do
  clock.t=k*0.02
  if k==10 then Say.say(s,'spotter','zone',2,{'yellow'},clock.t,{ttl=4}); Say.say(s,'spotter','side:incoming',2,{'incomingLeft'},clock.t,{ttl=1.2,once=true}) end
  Voice.step(v,clock.t)
 end
 local yellow=lastAt(v,'zone'); local incoming=lastAt(v,'side:incoming')
 check(incoming and incoming<0.4,'incoming said at once: '..tostring(incoming))
 check(yellow and yellow<1.6,'yellow said right after: '..tostring(yellow))
 local boxes=0; for _,p in ipairs(played) do if p:find('boxThisLap',1,true) or p:find('box_box',1,true) or p:find('this_lap',1,true) then boxes=boxes+1 end end
 local last=played[#played] or ''
 check(#played>=5 and not last:find('incoming',1,true) and not last:find('yellow',1,true),'box call said again after the safety calls: '..last)
 -- Témoin : une information du spotter (priorité 3) ne coupe pas le « box ».
 local v2,s2,c2=radio()
 Say.say(s2,'engineer','box',2,{'undercutGo','boxThisLap'},0,{ttl=15}); Voice.step(v2,0)
 c2.t=0.2; Say.say(s2,'spotter','gaps',3,{'gapAhead'},c2.t,{ttl=10}); Voice.step(v2,c2.t)
 check(v2.current and v2.current.key=='box','info does not cut the box call')
end

-- 6. Neutralisation venue après 0,7 du tour (arrêt de ce tour non jugé, entrée trop proche) : pas de « on reste
-- dehors » ; au tour suivant, l'arrêt qui fait gagner 6 s est annoncé. Témoin : arrêt jugé trop cher, « on reste dehors ».
function T.no_stay_out_before_the_stop_is_judged()
 local Strategist=require('src/strategist')
 local v=Voice.new({play=function(p) return {p=p} end,playing=function() return false end,stop=function() end})
 local F={cars={},count=1,player=0,isRace=true,trackLength=4000,started=true,laps=30,me={}}
 F.cars[0]={valid=true,kmh=200,spline=0.75,laps=9,position=3,pitlane=false}
 local d={neutral=true,neutralFor=6,red=false,standing='none',pitsClosed=false}
 local ctx={F=F,link={state='connected',d=d,cars={}},say=Say.new(v,{},'vox','FR',nil),voice=v,cfg=Config.defaults(),timing=Timing.new(),now=0,real=0}
 local function keys() local o={}; for _,q in ipairs(v.queue) do o[#o+1]=q.key end; return table.concat(o,' ') end
 local t=Strategist.new()
 t.ready=true; t.model={pitLane=22}; t.plan={ok=true,optimal=14,window={10,18},costs={[1]=104},cost=100,stops=1}
 Strategist.boxCalls(t,ctx)
 check(keys()=='','late in the lap: nothing yet ('..keys()..')')
 F.cars[0].laps=10; F.cars[0].spline=0.05; d.neutralFor=30; ctx.now=30; ctx.real=30
 Strategist.boxCalls(t,ctx)
 check(keys()=='boxNeutral','next lap: box under the neutralisation ('..keys()..')')
 -- Témoin : arrêt de ce tour 20 s plus cher (gain sous neutralisation insuffisant), jugé en début de tour.
 v.queue={}
 local t2=Strategist.new(); F.cars[0].laps=9; F.cars[0].spline=0.3; d.neutralFor=6; ctx.now=40; ctx.real=40
 t2.ready=true; t2.model={pitLane=22}; t2.plan={ok=true,optimal=14,window={10,18},costs={[1]=130},cost=100,stops=1}
 Strategist.boxCalls(t2,ctx)
 check(keys()=='stayOut','judged too costly: stay out ('..keys()..')')
end

-- 8. Perte de voie : un arrêt dont le tronçon de référence (tour précédent) était roulé sous neutralisation n'entre pas
-- dans la médiane (14 s mesurées au lieu de 22) ; l'arrêt reste rendu. Témoin : neutralisation finie avant le tronçon.
function T.pit_loss_not_learnt_from_a_slowed_reference()
 local SD=require('src/stratdata')
 -- Tour de 100 s ; tronçon de référence de l'entrée (0,95) à la sortie (0,05) roulé de 95 à 105 s.
 local snap={}
 for k=0,399 do snap[k]=k<=380 and k*0.25 or k*0.25-100 end
 local capture=function() return snap,400,100 end
 local function stop(slowFrom,slowTo)
  local d=SD.new()
  SD.observePit(d,3,false,200,94,0.94,capture,slowFrom,slowTo)
  SD.observePit(d,3,true,80,195,0.95,capture,slowFrom,slowTo)
  for k=1,299 do local t=195+k*0.1; SD.observePit(d,3,true,(t>200 and t<=203) and 0 or 60,t,0.0,capture,slowFrom,slowTo) end
  local r=SD.observePit(d,3,false,80,225,0.05,capture,slowFrom,slowTo)
  return r,d.laneLoss
 end
 local r,loss=stop(-5,98)
 check(r~=nil,'stop still observed (rival tyre age)')
 check(loss==nil,'reference under neutralisation: not learnt ('..tostring(loss)..')')
 local r2,loss2=stop(nil,nil)
 check(r2 and loss2 and math.abs(loss2-17)<0.3,'control: clean reference learnt ('..tostring(loss2)..')')
 local _,loss3=stop(120,170)
 check(loss3 and math.abs(loss3-17)<0.3,'control: neutralisation between the reference and the stop ('..tostring(loss3)..')')
 local _,loss4=stop(200,240)
 check(loss4==nil,'neutralisation during the lane: not learnt ('..tostring(loss4)..')')
end

-- 11. Consigne d'économie de carburant en cours : à la ligne, ni « attaque » ni « il est à portée ». Témoin : sans
-- économie, l'attaque est dite.
function T.no_push_while_saving_fuel()
 local Engineer=require('src/engineer')
 local function run(saving)
  local files={}
  for _,c in pairs(Catalog.clips) do files['FR/'..c.FR]=true end
  for n=1,Catalog.maxPosition do files['FR/'..Catalog.positionFile(n)]=true end
  local v=Voice.new({play=function() return {} end,playing=function() return false end,stop=function() end})
  local s=Say.new(v,files,'vox','FR')
  local me={valid=true,laps=5,position=4,pitlane=false,lastMs=0}
  local cars={[0]=me,[1]={valid=true,position=3,pitlane=false},[2]={valid=true,position=5,pitlane=false}}
  local F={isRace=true,player=0,count=3,laps=20,cars=cars,me={kers=false,p2p=0,drsPresent=false}}
  local ctx={F=F,cfg=Config.defaults(),say=s,link={d={neutral=false,red=false,panelDecided='none',finished=false}},real=500,now=500,timing={}}
  local gap,pace=Timing.gap,Timing.pace
  Timing.gap=function(_,a,b) local i=a==0 and b or a; return i==1 and 0.8 or 3.0 end
  Timing.pace=function() return 90 end
  local e=Engineer.new(); e.position=4; e.fuelSign=saving and -1 or 0
  local ok,err=pcall(Engineer.pace,e,ctx,true)
  Timing.gap,Timing.pace=gap,pace
  if not ok then error(err,0) end
  local txt={}; for _,q in ipairs(v.queue) do txt[#txt+1]=q.key..':'..tostring(q.text) end
  return table.concat(txt,' | ')
 end
 local saving=run(true)
 check(not saving:find('Attaque',1,true) and not saving:find('portée',1,true),'saving fuel: no push ('..saving..')')
 local normal=run(false)
 check(normal:find('Attaque',1,true)~=nil,'control: push said ('..normal..')')
end

-- 15. Caméra qui passe d'une voiture à l'autre toutes les 3 s (journal du 14/12/2026 : « Tu es P10 », « P8 », « P6 » en
-- 7 s) : un seul briefing ; une voiture regardée plus de BRIEF_AGAIN s après : le sien.
function T.one_briefing_across_camera_hops()
 local Spectator=require('src/spectator')
 local ctx,v,clock=scene()
 for i=2,3 do ctx.F.cars[i]={valid=true,x=0,y=0,z=(i-0.5)*300,lookX=0,lookZ=1,kmh=200,spline=0.5+i*0.05,laps=5,position=i+5,pitlane=false,name='C'..i,len=4.7,hit=-1,retired=false} end
 ctx.F.count=4
 local gap=Timing.gap; Timing.gap=function() return 1.2 end
 local ok,err=pcall(function()
  local st=Spectator.new()
  local t=0
  local function watch(i,dur) for _=1,math.floor(dur/0.1+0.5) do t=t+0.1; clock.t=t; ctx.now=t; ctx.real=t; Spectator.step(st,ctx,i,nil); Voice.step(v,t) end end
  watch(1,3); watch(2,3); watch(3,3)
  check(spoken(v,'gaps')==1,'one briefing over three hops: '..spoken(v,'gaps'))
  watch(1,25); watch(2,3)
  check(spoken(v,'gaps')==2,'briefing again after '..Spectator.BRIEF_AGAIN..' s: '..spoken(v,'gaps'))
 end)
 Timing.gap=gap
 if not ok then error(err,0) end
end

-- 16. Retour de la radio de la voiture regardée : la voie des stands fermée pendant l'absence est dite ; fermée puis
-- rouverte pendant l'absence : rien.
function T.lasting_changes_told_after_the_watched_car_radio()
 local function run(closedOnReturn,closedMeanwhile)
  local ctx,v=scene()
  local s=Spotter.new()
  for k=1,3 do ctx.now=k*0.1; ctx.real=ctx.now; ctx.link.d.serial=ctx.link.d.serial+1; Spotter.step(s,ctx) end
  v.queue={}
  Spotter.resync(s,true)
  ctx.link.d.pitsClosed=closedOnReturn
  for k=1,3 do ctx.now=10+k*0.1; ctx.real=ctx.now; ctx.link.d.serial=ctx.link.d.serial+1; Spotter.step(s,ctx) end
  for _,q in ipairs(v.queue) do if q.key=='pitLaneClosed' then return q.text end end
  return nil
 end
 check(run(true)~=nil,'pit lane closed during the absence: told')
 check(run(false)==nil,'closed and reopened during the absence: nothing')
end

-- 7. Temps de relais maximal du profil (40 min à 100 s le tour : 24 tours) : aucun relais du plan ne le dépasse, le
-- relais en cours compte le temps déjà roulé. Témoin : sans limite, un seul arrêt (relais de 34 tours).
function T.plan_respects_the_max_stint_time()
 local S=require('src/strategy')
 local function plan(stintMax,stintNow)
  local m=S.defaultModel()
  m.base=100; m.fuelPerLap=2.8; m.tank=100; m.fuel=100; m.fuelMargin=4.8; m.degLinear=0.03; m.age0=0; m.pitLane=22
  m.stintMax=stintMax; m.stintNow=stintNow
  return S.solve(m,{done=0,total=60,mandatory=0})
 end
 local function longest(p) local prev,most=0,0; for _,x in ipairs(p.laps) do most=math.max(most,x-prev); prev=x end; return math.max(most,60-prev),p.laps[1] end
 local free=plan(nil,nil)
 check(free.ok and free.stops==1 and longest(free)>24,'control: one stop, stint over 24 laps ('..free.stops..', '..longest(free)..')')
 local lim=plan(24,24)
 check(lim.ok and lim.stops>=2 and longest(lim)<=24,'max stint: no stint over 24 laps ('..lim.stops..' stops, '..longest(lim)..')')
 local late=plan(24,10)
 local _,first=longest(late)
 check(late.ok and first<=10,'current stint already 14 laps old: first stop by lap 10 ('..tostring(first)..')')
end

-- 9. 20 tours à 3 L/tour, 64,5 L à bord, marge de 2 L + 1 tour (5 L) : arrivée prévue avec 4,5 L, au-dessus du
-- plancher de 2 L ; pas d'arrêt (il coûtait 29 s), économie de 0,5 L comptée. Témoin : 60,5 L (sous le plancher), arrêt.
function T.small_fuel_shortfall_is_saved_not_stopped()
 local S=require('src/strategy')
 local function plan(fuel,margin,done)
  local m=S.defaultModel()
  m.base=100; m.fuelPerLap=3.0; m.tank=100; m.fuel=fuel; m.fuelMargin=margin or 5; m.fuelFloor=2
  m.wearF=nil; m.wearR=nil; m.degLinear=0.02; m.age0=10; m.pitLane=22
  return S.solve(m,{done=done or 10,total=30,mandatory=0})
 end
 local p=plan(64.5)
 check(p.ok and p.stops==0,'4.5 L at the finish: no stop ('..tostring(p.stops)..', optimal '..tostring(p.optimal)..')')
 local q=plan(60.5)
 check(q.ok and q.stops==1,'control: 0.5 L at the finish, under the 2 L floor: one stop ('..tostring(q.stops)..')')
 -- Économie bornée : 5 tours à faire et 3 L de trop peu (20 % par tour) : arrêt ; 3 tours de réserve et 9 L de trop peu
 -- sur 20 tours (15 %) : arrêt.
 local r=plan(17,5,25)
 check(r.ok and r.stops==1,'5 laps, 3 L short (20 % a lap): stop ('..tostring(r.stops)..')')
 local u=plan(62,11)
 check(u.ok and u.stops==1,'3 reserve laps, 9 L short over 20 laps: stop ('..tostring(u.stops)..')')
end

-- 4. Voiture qui flotte à la limite (latérale 1,25 / 1,40 m toutes les 0,7 s ; ou au quart arrière, 5,6 m / 4,5 m) :
-- plus de « gauche, dégagé, gauche » en boucle. Témoin : elle décroche vraiment (10 m), « dégagé » en 0,6 s.
function T.side_does_not_flip_at_the_edge()
 local Proximity=require('src/proximity')
 local function run(move,dur)
  local p=Proximity.new(); local me={x=0,z=0,lookX=0,lookZ=1,kmh=150}
  local cars={[0]={valid=true,x=0,z=0},[1]={valid=true,x=2.5,z=-3}}
  local seq={}
  for k=1,math.floor(dur*60) do
   local t=k/60
   if t>1 then move(cars[1],t) end
   for _,e in ipairs(Proximity.step(p,me,cars,2,0,t)) do if e~='stillLeft' then seq[#seq+1]=string.format('%s@%.2f',e,t) end end
  end
  return seq
 end
 local lat=run(function(c,t) c.x=(math.floor((t-1)/0.7)%2==0) and 1.25 or 1.40 end,10)
 check(#lat==1,'lateral hover: one call only ('..table.concat(lat,' ')..')')
 local long=run(function(c,t) c.z=(math.floor((t-1)/0.85)%2==0) and -5.6 or -4.5 end,10)
 check(#long==1,'rear quarter hover: one call only ('..table.concat(long,' ')..')')
 local gone=run(function(c) c.z=-14 end,3)
 local at=gone[2] and tonumber(gone[2]:match('@(.+)'))
 check(gone[2] and gone[2]:find('clear',1,true) and at<1.7,'control: car really gone, clear in 0.6 s ('..table.concat(gone,' ')..')')
end

-- 5. Voiture qui arrive 55 à 70 km/h plus vite (réglage Anticipation) : « voiture qui arrive » dit au moins 1 s avant
-- d'être à côté (avant : rien au-delà de 45 km/h d'écart). Témoin : 20 km/h, toujours annoncée.
function T.fast_car_gets_its_early_warning()
 for _,delta in ipairs({20,55,70}) do
  local ctx,v,clock=scene({kmh=150,x=2.6})
  ctx.cfg.anticipation=true
  ctx.F.lap0=0
  local c=ctx.F.cars[1]; c.z=-40; c.kmh=150+delta; c.position=4; c.spline=0.5-40/4000
  local s=Spotter.new()
  local t,warnAt=0,nil
  for _=1,250 do
   t=t+1/60; clock.t=t; ctx.now=t; ctx.real=t; ctx.link.d.serial=ctx.link.d.serial+1
   c.z=c.z+(delta/3.6)/60; c.spline=0.5+c.z/4000
   Spotter.step(s,ctx); Voice.step(v,t)
   if not warnAt and lastAt(v,'side:incoming') then warnAt=c.z end
  end
  check(warnAt and warnAt<=-(4.7+0.3)-delta/3.6,'closing '..delta..' km/h: warned 1 s ahead or more (car at '..tostring(warnAt)..' m)')
 end
end

-- 3 bis. « Box, box » (priorité 2) coupé par « il arrive », puis sa reprise coupée par un jaune : il est encore redit.
function T.box_call_survives_two_spotter_cuts()
 local v,s,clock=radio()
 local played={}
 local play=v.port.play
 v.port.play=function(p,...) played[#played+1]=p; return play(p,...) end
 Say.say(s,'engineer','box',2,{'undercutGo','boxThisLap'},0,{ttl=15}); Voice.step(v,0)
 local box=played[1]
 for k=1,500 do
  clock.t=k*0.02
  if k==10 then Say.say(s,'spotter','side:incoming',2,{'incomingLeft'},clock.t,{ttl=1.2,once=true}) end
  if k==75 then Say.say(s,'spotter','zone',2,{'yellow'},clock.t,{ttl=4}) end
  Voice.step(v,clock.t)
 end
 local starts=0; for _,p in ipairs(played) do if p==box then starts=starts+1 end end
 -- Beta 2.3.3 : la reprise attend le calme (2 s après chaque alerte) ; le jaune passe avant elle, coupée une fois seulement.
 check(starts>=2,'box call cut, then said after the alerts: '..starts)
 local last=0; for i,p in ipairs(played) do if p==box then last=i end end
 check(last>0 and played[#played]~=nil and not played[#played]:find('yellow',1,true) and not played[#played]:find('incoming',1,true),'box said last: '..tostring(played[#played]))
end
-- 17 (journal du 15/12/2026, 07:25) : voiture de sécurité déjà en piste, la caméra passe d'une voiture à l'autre puis
-- revient au joueur : « voiture de sécurité déployée » n'est pas redit à chaque voiture (7 fois en 170 s). Témoin : la
-- voiture de sécurité appelée pendant qu'une voiture est regardée est dite une fois, et sa sortie en piste aussi.
function T.safety_car_not_repeated_on_camera_hops()
 local Spectator=require('src/spectator')
 local function run(calledWhileWatching)
  local ctx,v,clock=scene()
  for i=2,3 do ctx.F.cars[i]={valid=true,x=0,y=0,z=(i-0.5)*300,lookX=0,lookZ=1,kmh=120,spline=0.5+i*0.05,laps=5,position=i+5,pitlane=false,name='C'..i,len=4.7,hit=-1,retired=false} end
  ctx.F.count=4
  local d=ctx.link.d
  if not calledWhileWatching then d.neutral=true; d.neutralMode='sc'; d.safetyPhase='out'; d.deltaOn=true end
  local gap=Timing.gap; Timing.gap=function() return 1.2 end
  local ok,err=pcall(function()
   local me=Spotter.new(); local st=Spectator.new(); local t=0
   local function watch(i,dur,at)
    for k=1,math.floor(dur/0.1+0.5) do
     t=t+0.1; clock.t=t; ctx.now=t; ctx.real=t; d.serial=d.serial+1
     if at then at(k) end
     if not Spectator.step(st,ctx,i,me) then Spotter.step(me,ctx) end
     Voice.step(v,t)
    end
   end
   watch(-1,3); watch(1,4)
   watch(2,4,calledWhileWatching and function(k) if k==5 then d.neutral=true; d.neutralMode='sc'; d.safetyPhase='call'; d.deltaOn=true end end)
   watch(3,4,calledWhileWatching and function(k) if k==20 then d.safetyPhase='out' end end)
   watch(2,4); watch(1,4); watch(-1,4)
  end)
  Timing.gap=gap
  if not ok then error(err,0) end
  return spoken(v,'neutral'),spoken(v,'scOut')
 end
 local n=run(false)
 check(n==1,'safety car already out: said once over five camera hops and the return ('..n..')')
 local c,o=run(true)
 check(c==1 and o==1,'control: called while watching, said once, then its exit once ('..c..', '..o..')')
end
return T
