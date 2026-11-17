-- Revue du 16/11/2026 du spotter et de la radio de la voiture regardée : un test par correctif, chacun avec son cas
-- témoin (l'annonce part quand elle est vraie, se tait quand elle est périmée).
local Voice=require('src/voice')
local Say=require('src/say')
local Config=require('src/config')
local Layout=require('src/bridge_layout')
local Timing=require('src/timing')
local Spotter=require('src/spotter')
local Spectator=require('src/spectator')
local Helpers=require('tests/helpers')
local check=Helpers.check
local T={}
local function bridge(over)
 local d={}
 for _,f in ipairs(Layout.fields) do if f[2]=='bool' then d[f[1]]=false elseif f[2]=='string' then d[f[1]]='' else d[f[1]]=0 end end
 d.serial=1; d.standing='none'; d.giveBack=-1; d.slowCar=-1; d.playerStintFor=-1; d.panelDecided='none'
 for k,v in pairs(over or {}) do d[k]=v end
 return d
end
local LC={valid=true,incident=false,onTrack=true,still=0,spin=false,wrong=false,safety=false,timeAdded=0,pending=0,cutLeft=0,
 sanctionDq=false,flagDq=false,mistakeId=0,strikes=0,called=false,retired=false}
local function carLink(over) local t={}; for k,v in pairs(LC) do t[k]=v end; for k,v in pairs(over or {}) do t[k]=v end; return t end
-- Joueur (indice 0, P3 par défaut) au milieu d'une piste de 4000 m ; voitures {spline, x, z, kmh, position, lc}.
local function scene(cars,opts)
 opts=opts or {}
 local port={play=function(p) return {p=p} end,playing=function() return false end,stop=function() end}
 local v=Voice.new(port)
 local F={cars={},count=#cars+1,player=0,isRace=opts.race~=false,trackLength=4000,pitSpeed=80,started=true,laps=20,focus=-1,
  me={damage={0,0,0,0,0},susp={0,0,0,0},hit=-1,tyres={{blown=false},{blown=false},{blown=false},{blown=false}},wheelsOut=0,cuts=0,lapValid=true,brake=0,yaw=0},
  view={ok=false,tyres={{core=0},{core=0},{core=0},{core=0}},brakes={0,0,0,0}}}
 F.cars[0]={valid=true,x=0,y=0,z=0,lookX=0,lookZ=1,kmh=opts.kmh or 200,spline=0.5,laps=opts.laps or 5,position=opts.pos or 3,
  pitlane=false,name='Moi',len=4.7,hit=-1,retired=false}
 for i,c in ipairs(cars) do
  local spline=c.spline or 0.5
  F.cars[i]={valid=true,x=c.x or 0,y=0,z=c.z or (spline-0.5)*4000,lookX=0,lookZ=1,kmh=c.kmh or 200,spline=spline,laps=c.laps or 5,
   position=c.position or (i<3 and i or i+1),pitlane=false,name='Voiture '..i,len=4.7,hit=-1,retired=false}
 end
 local link={state='connected',d=bridge(opts.d),cars={},remoteRelease='2.0.0'}
 for i,c in ipairs(cars) do if c.lc then link.cars[i]=carLink(c.lc) end end
 if opts.me then link.cars[0]=carLink(opts.me) end
 local cfg=Config.defaults()
 local ctx={F=F,link=link,say=Say.new(v,{},'vox','FR',nil),voice=v,cfg=cfg,timing=Timing.new(),now=0,real=0}
 return ctx,v
end
local function at(ctx,t) ctx.now=t; ctx.real=t; ctx.link.d.serial=ctx.link.d.serial+1 end
-- Une image du joueur : son spotter, puis la radio (Voice.step, comme dans l'app, horloge de la radio).
-- Horloge de la radio avancée comme Voice.step (v.clock, et v.steady : 0,25 s au plus par image).
local function tick(v,t) local dt=t-v.clock; if dt>0 then v.steady=(v.steady or 0)+math.min(dt,0.25) end; v.clock=t end
local function frame(s,ctx,t) at(ctx,t); Spotter.step(s,ctx); tick(ctx.voice,t) end
local function count(v,key) local n=0; for _,q in ipairs(v.queue) do if q.key==key then n=n+1 end end return n end
local function keys(v) local t={}; for _,q in ipairs(v.queue) do t[#t+1]=q.key end; return table.concat(t,' ') end
local function with(module,name,fn,body)
 local old=module[name]; module[name]=fn
 local ok,err=pcall(body)
 module[name]=old
 if not ok then error(err,0) end
end
-- 1. Radio de la voiture regardée pendant 60 s : au retour, rien de ce qui a changé pendant ce temps (pénalité d'un
-- rival, abandon du voisin, erreur d'une IA, coupe du joueur) n'est dit ; ensuite, un nouveau changement l'est.
function T.no_stale_calls_after_the_watched_car_radio()
 local ctx,v=scene({{spline=0.55,position=2,lc={}},{spline=0.3,position=4,lc={}}},{pos=3})
 ctx.cfg.hazards=true
 local s=Spotter.new()
 frame(s,ctx,1); frame(s,ctx,1.1); v.queue={}
 local st=Spectator.new(); ctx.F.focus=1
 Spectator.step(st,ctx,1,s); tick(ctx.voice,2)
 ctx.link.cars[1].timeAdded=5; ctx.F.cars[2].retired=true; ctx.link.cars[1].mistakeId=3; ctx.F.me.cuts=2
 for k=1,60 do at(ctx,2+k); Spectator.step(st,ctx,1,s); tick(ctx.voice,2+k) end
 at(ctx,62.5); Spectator.step(st,ctx,-1,s); v.queue={}
 for k=1,5 do frame(s,ctx,62.5+k*0.1) end
 check(#v.queue==0,'back to the player: nothing stale: '..keys(v))
 ctx.link.cars[1].timeAdded=10; frame(s,ctx,63.5)
 check(count(v,'rival:1')==1,'new penalty after the return: said')
end
-- 2. Absence sans radio de la voiture regardée (liaison suspendue, simulation en marche) : vue sur l'horloge de la
-- radio, même résultat ; un à-coup du jeu (une image longue, radio arrêtée aussi) n'est pas une absence.
function T.gap_seen_on_the_radio_clock()
 local ctx,v=scene({{x=2.5,z=0,spline=0.5,position=2,lc={}}},{pos=3})
 local s=Spotter.new()
 for k=1,10 do frame(s,ctx,k*0.1) end
 check(s.prox.left and count(v,'side:left')==1,'car on the left')
 v.started['side:left']=0.5; v.queue={}
 -- 60 s sans le spotter (la radio tourne) : la voiture est partie loin derrière, le rival a pris une pénalité.
 ctx.F.cars[1].z=-2000; ctx.F.cars[1].spline=0; ctx.link.cars[1].timeAdded=5
 for k=1,600 do tick(ctx.voice,1+k*0.1) end
 for k=1,10 do frame(s,ctx,61+k*0.1) end
 check(#v.queue==0,'after the gap: no « clear » nor stale penalty: '..keys(v))
 -- À-coup de 2 s (aucune image de radio entre-temps) : le changement est dit.
 ctx.link.cars[1].timeAdded=10; at(ctx,64); Spotter.step(s,ctx)
 check(count(v,'rival:1')==1,'long frame: still compared, penalty said')
end
-- 3. Chaque détecteur repart de rien en silence après Spotter.resync, puis dit le changement suivant.
function T.each_detector_rebaselines_silently()
 local ctx,v=scene({{spline=0.55,position=2,lc={mistakeId=1}},{spline=0.48,position=4,lc={}}},{pos=3,me={strikes=1}})
 ctx.link.d.trackWarnings=3; ctx.cfg.hazards=true
 local s=Spotter.new()
 frame(s,ctx,1); frame(s,ctx,1.1); v.queue={}
 -- État changé pendant l'absence, puis reprise.
 ctx.link.cars[1].timeAdded=5; ctx.link.cars[1].mistakeId=2; ctx.link.cars[0].strikes=2; ctx.F.cars[2].retired=true; ctx.F.me.cuts=3
 Spotter.resync(s)
 frame(s,ctx,2); frame(s,ctx,2.1); frame(s,ctx,2.2)
 check(#v.queue==0,'re-baselined in silence: '..keys(v))
 -- Changements suivants : dits.
 ctx.link.cars[1].timeAdded=10; ctx.link.cars[1].mistakeId=3; ctx.link.cars[0].strikes=3; ctx.F.me.cuts=4
 ctx.F.cars[2].retired=false; frame(s,ctx,2.3); ctx.F.cars[2].retired=true; frame(s,ctx,2.4)
 check(count(v,'rival:1')==1,'rival penalty: '..keys(v))
 check(count(v,'mistake')==1,'AI mistake: '..keys(v))
 check(count(v,'strike')==1,'track limits warning: '..keys(v))
 check(count(v,'retired:2')==1,'retirement: '..keys(v))
end
-- 4. Drapeau bleu interrompu par un panneau plus prioritaire : « prépare-toi » dit une fois ; après 3 s sans bleu, un
-- nouveau bleu est un nouvel épisode.
function T.blue_advise_once_across_panel_interruptions()
 local ctx,v=scene({{spline=0.45}})
 ctx.side={traffic={live=true,value={blue='lap',stage='advise',car=1,gap=80,closing=20,count=1},at=0},weather={},now=0}
 local s=Spotter.new()
 local said={}
 local function step(t,panel)
  ctx.link.d.panelDecided=panel; ctx.side.now=t; ctx.side.traffic.at=t
  frame(s,ctx,t)
  for _,q in ipairs(v.queue) do said[#said+1]=q.key end
  v.queue={}
 end
 step(0,'none'); step(0.1,'blue'); step(0.6,'white'); step(1.0,'blue'); step(1.4,'drs'); step(1.8,'blue')
 local n=0; for _,k in ipairs(said) do if k=='blueAdvise' then n=n+1 end end
 check(n==1,'advise once: '..table.concat(said,' '))
 said={}
 step(2,'none'); step(3,'none'); step(5.5,'none'); step(5.6,'blue')
 check(said[1]=='blueAdvise','new blue after 3 s without: advised again: '..table.concat(said,' '))
end
-- 5. Voiture du joueur absente du pont une image : l'avertissement de limites déjà dit n'est pas redit.
function T.strikes_hold_across_a_missing_frame()
 local ctx,v=scene({{spline=0.9}},{me={strikes=1}})
 ctx.link.d.trackWarnings=3
 local s=Spotter.new()
 frame(s,ctx,1); frame(s,ctx,1.1)
 ctx.link.cars[0].valid=false; frame(s,ctx,1.2)
 ctx.link.cars[0].valid=true; frame(s,ctx,1.3)
 check(count(v,'strike')==0,'missing frame: nothing re-said')
 ctx.link.cars[0].strikes=2; frame(s,ctx,1.4)
 check(count(v,'strike')==1,'next warning said')
end
-- 6. Place inconnue (0) : ni pénalité ni abandon « devant » ; abandon vu par AdvancedIA (pont v2) : dit.
function T.unknown_position_is_neither_ahead_nor_behind()
 local ctx,v=scene({{spline=0.6,position=0,lc={}},{spline=0.3,position=0,lc={}},{spline=0.4,position=4,lc={}}},{pos=1})
 local s=Spotter.new()
 frame(s,ctx,1); frame(s,ctx,1.1)
 ctx.link.cars[1].timeAdded=5; ctx.F.cars[2].retired=true; frame(s,ctx,2)
 check(#v.queue==0,'position 0: nothing: '..keys(v))
 -- Témoins : P2 juste derrière le joueur P1, abandon marqué par AdvancedIA seulement (AC ne le voit pas).
 ctx.F.cars[3].position=2; frame(s,ctx,2.1)
 ctx.link.cars[3].retired=true; frame(s,ctx,2.2)
 check(count(v,'retired:3')==1,'retirement seen by AdvancedIA: said: '..keys(v))
 ctx.link.cars[3].timeAdded=5; frame(s,ctx,2.3)
 check(count(v,'rival:3')==1,'known position: penalty said')
end
-- 7. Arrivée sur une voiture regardée : son appel aux stands, ses pneus et ses freins du moment ne sont pas dits ;
-- leurs changements ensuite le sont.
function T.watched_car_engineer_baselines_on_entry()
 local ctx,v=scene({{spline=0.6,lc={called=true}},{spline=0.3}})
 ctx.F.focus=1
 local view=ctx.F.view; view.ok=true
 for k=1,4 do view.tyres[k]={core=120,opt=85} end
 view.brakes={900,900,300,300}
 local st=Spectator.new()
 at(ctx,1); Spectator.step(st,ctx,1,nil)
 check(count(v,'box')==0 and count(v,'tyreTemp')==0 and count(v,'brakes')==0,'entry: nothing from the engineer: '..keys(v))
 v.queue={}
 ctx.link.cars[1].called=false; view.brakes={300,300,300,300}; for k=1,4 do view.tyres[k]={core=85,opt=85} end
 at(ctx,1.1); Spectator.step(st,ctx,1,nil)
 ctx.link.cars[1].called=true; view.brakes={900,900,300,300}; for k=1,4 do view.tyres[k]={core=120,opt=85} end
 at(ctx,1.2); Spectator.step(st,ctx,1,nil)
 check(count(v,'box')==1 and count(v,'tyreTemp')==1 and count(v,'brakes')==1,'changes said: '..keys(v))
 check(st.d.giveBack==-1 and st.d.zoneCar==-1,'neutral bridge: no give-back, no yellow-zone car')
end
-- 8. Côte à côte : une autre voiture prend la place de la première avant « dégagé » ; « tu es passé » juge la
-- dernière voiture à côté (partie devant : « dégagé » simple ; restée derrière : « tu es passé »).
function T.clear_passed_judges_the_last_car_alongside()
 for _,bAhead in ipairs({true,false}) do
  local ctx,v=scene({{x=2.5,z=0,spline=0.5},{x=2.6,z=-30,spline=0.5}})
  local s=Spotter.new()
  local t=0
  local function run(n) for _=1,n do t=t+0.05; frame(s,ctx,t) end end
  run(10)
  check(s.prox.left and count(v,'side:left')==1,'car A on the left')
  v.started['side:left']=t; v.queue={}
  -- A recule loin derrière pendant que B se met à sa place.
  ctx.F.cars[1].z=-30; ctx.F.cars[2].z=-1; run(4)
  check(s.prox.left and s.prox.leftCar==2,'B now the car on the left')
  ctx.F.cars[2].z=bAhead and 12 or -12; run(20)
  local q=nil; for _,e in ipairs(v.queue) do if e.key=='side:clear' then q=e end end
  check(q,'clear said')
  check((q.sense=='clearPassed')==not bAhead,'B '..(bAhead and 'ahead' or 'behind')..': '..tostring(q.sense))
 end
end
-- 9. Ouverture de la fenêtre : le tour d'arrêt est celui du « box » déjà engagé (t.boxLap), sinon le tour optimal.
function T.window_open_gives_the_committed_box_lap()
 for _,box in ipairs({13,false}) do
  local ctx,v=scene({})
  local t={ready=true,boxLap=box,plan={ok=true,optimal=15,window={12,18}}}
  ctx.strategist=function() return t end
  local s=Spotter.new()
  ctx.link.d.pitState='pending'; frame(s,ctx,1)
  ctx.link.d.pitState='open'; ctx.link.d.pitDue=1; frame(s,ctx,1.1)
  local q=nil; for _,e in ipairs(v.queue) do if e.key=='pitCall' then q=e end end
  local want=box and '13' or '15'
  check(q and q.text:find(want,1,true),'lap '..want..': '..tostring(q and q.text))
 end
end
-- 10. Écart des voitures derrière : calculé au plus une fois par relevé (0,25 s), pas à chaque image ; le rythme de
-- rapprochement reste mesuré.
function T.closing_gap_computed_once_per_sample()
 local ctx=scene({{spline=0.5-100/4000,kmh=220}})
 ctx.cfg.sideBySide=false
 local s=Spotter.new()
 local calls=0; local gap=3
 local real=Timing.trackGap
 with(Timing,'trackGap',function(tm,a,b,now) if a==0 and b==1 then calls=calls+1; return gap end return real(tm,a,b,now) end,function()
  for k=1,120 do gap=3-k*0.01; frame(s,ctx,1+k/60) end
 end)
 check(calls>=8 and calls<=9,'about 8 samples in 2 s: '..calls)
 local g,rate=Spotter.closing(s,1)
 check(g and rate and rate>0.5,'closing still measured: '..tostring(g)..' '..tostring(rate))
end
-- Essai du 17/11/2026 : « Tu es P1 », « Tu es P11 » à chaque changement de caméra pendant le tour de formation. Arrivée
-- sur une voiture regardée : rien avant le départ ; position seule sous neutralisation ; position et écarts en course.
function T.watched_car_briefing_waits_for_the_start()
 local cases={{d={standing='form',neutral=true,neutralMode='fcy'},n=0},{d={standing='grid'},n=0},{d={standing='lights'},n=0},
  {d={standing='roll',neutral=true},n=0},{d={standing='go'},n=0},{d={red=true},n=0},{d={neutral=true,safetyPhase='deployed'},n=1,gaps=false},
  {d={},n=1,gaps=true}}
 with(Timing,'gap',function() return 1.2 end,function()
  for k,c in ipairs(cases) do
   local ctx,v=scene({{spline=0.6},{spline=0.3}},{d=c.d,me={}})
   ctx.F.focus=1
   local st=Spectator.new()
   at(ctx,1); Spectator.step(st,ctx,1,nil)
   local q
   for _,e in ipairs(v.queue) do if e.key=='gaps' then q=e end end
   check(count(v,'gaps')==c.n,'case '..k..': briefing count '..count(v,'gaps')..': '..keys(v)..' '..tostring(q and q.text))
   if q then check((tostring(q.text):find('cart')~=nil)==c.gaps,'case '..k..': gaps '..(c.gaps and 'said' or 'left out')..': '..tostring(q.text)) end
  end
 end)
end
-- Tours consommés par le départ d'AdvancedIA (F.lap0) : tour de formation compté par AC (ligne franchie juste après le
-- vert ou les feux), départ avorté (un tour de plus) ; départ arrêté seul ou course sans départ d'AdvancedIA : aucun.
function T.start_laps_counted_only_for_the_start()
 local Position=require('src/position')
 local function run(seq)
  local F={isRace=true,count=2,cars={[0]={valid=true,laps=0},{valid=true,laps=0}}}
  local st=Position.startNew()
  for _,x in ipairs(seq) do
   F.cars[0].laps=x[3]; F.cars[1].laps=math.max(0,x[3]-1)
   Position.startStep(st,F,{standing=x[2]},x[1])
  end
  return F.lap0,st.done
 end
 local base,done=run({{0,'form',0},{80,'form',0},{85,'roll',0},{90,'none',0},{94,'none',1},{200,'none',2}})
 check(base==1 and done,'formation then rolling start: 1 lap, then frozen: '..tostring(base))
 base=run({{0,'form',0},{85,'grid',0},{88,'lights',0},{91,'go',0},{92,'go',1},{200,'none',2}})
 check(base==1,'formation then standing start: 1 lap: '..tostring(base))
 base=run({{0,'form',0},{85,'grid',0},{90,'form',1},{180,'grid',1},{185,'go',1},{186,'none',2},{290,'none',3}})
 check(base==2,'aborted start, one more formation lap: 2 laps: '..tostring(base))
 base,done=run({{0,'grid',0},{3,'lights',0},{6,'go',0},{8,'none',0},{100,'none',1}})
 check(base==0 and done,'standing start without formation: none')
 base=run({{0,'none',0},{100,'none',1},{200,'none',2},{300,'grid',2},{305,'go',2},{306,'none',3}})
 check(base==0,'plain start, red-flag standing restart later: none')
 base=run({{0,'none',5},{10,'none',5},{100,'none',6}})
 check(base==0,'app loaded mid-race: none')
 local F={isRace=true,lap0=1}
 check(Position.raceLaps(F,{laps=1})==0 and Position.raceLaps({},{laps=3})==3,'race laps')
end
return T
