-- Depuis la racine : luajit tests/regression_radio.lua
-- Modules métier réels, horloge déterministe et port audio sans CSP ni accès aux données du pilote.
local Voice=require('src/voice')
local Say=require('src/say')
local Spotter=require('src/spotter')
local Emergency=require('src/emergency')
local Spectator=require('src/spectator')
local Timing=require('src/timing')
local Side=require('src/side')
local Config=require('src/config')
local Layout=require('src/bridge_layout')
local Catalog=require('src/catalog')
local files={}
Catalog.eachFile(function(path) files[path]=true end)
Say.strict=true
local passed=0
local function test(name,fn)
 local ok,err=pcall(fn)
 assert(ok,name..' - '..tostring(err))
 passed=passed+1
end
local function fields(layout)
 local t={}
 for _,f in ipairs(layout) do
  if f[2]=='bool' then t[f[1]]=false elseif f[2]=='string' then t[f[1]]='' else t[f[1]]=0 end
 end
 return t
end
local function scene()
 local c={now=0,real=0,timing=Timing.new(),side=Side.new(),cfg=Config.defaults(),s=Spotter.new(),emergency=Emergency.new(),sounds={}}
 local function play(path)
  local q=c.voice.current
  local h={at=c.real,key=q.key,sense=q.sense,path=path,untilAt=c.real+((c.lengths or {})[q.key] or 1),call=q}
  c.sounds[#c.sounds+1]=h
  return h
 end
 c.voice=Voice.new({play=play,playing=function(h) return c.real<h.untilAt end,stop=function(h) h.cut=c.real end})
 c.say=Say.new(c.voice,files,'vox','EN'); c.say.vary=false
 local cfg=c.cfg
 cfg.hazards=false; cfg.gaps=false; cfg.rivalPenalties=false; cfg.fasterBehind=false; cfg.backmarkers=false
 c.F={player=0,count=3,started=true,isRace=true,trackLength=5000,cars={},focus=0,
  me={tyres={{},{},{},{}},damage={},susp={},hit=-1,brake=0},view={ok=false,tyres={},brakes={}}}
 local d=fields(Layout.fields)
 d.panelDecided='none'; d.standing='none'; d.giveBack=-1; d.slowCar=-1; d.zoneCar=-1
 d.pitState='off'; d.safetyPhase='none'; d.neutralMode='local'
 c.link={state='connected',d=d,cars={}}
 for i=0,2 do
  c.F.cars[i]={valid=true,x=i*50,y=0,z=0,lookX=0,lookZ=1,kmh=180,spline=.4+i*.1,position=i+1,laps=2,name='C'..i}
  local lc=fields(Layout.car); lc.valid=true; c.link.cars[i]=lc
 end
 c.cars=c.F.cars; c.me=c.cars[0]; c.d=d
 c.trackLateral=function(x) return -x/5 end
 function c:step(t,silent)
  self.now=t; self.real=t; d.serial=d.serial+1
  Spotter.step(self.s,self)
  if not silent then Voice.step(self.voice,t) end
 end
 function c:run(a,b)
  for k=a,b do self:step(k/60) end
 end
 function c:em(t)
  self.real=t; self.now=t
  Emergency.step(self.emergency,self,1/60)
  Voice.step(self.voice,t)
 end
 function c:count(key)
  local n=0
  for _,e in ipairs(self.sounds) do if e.key==key then n=n+1 end end
  return n
 end
 -- Annonces (et non clips) d'une clé, dans l'ordre où elles ont commencé.
 function c:calls(key)
  local list,seen={},{}
  for _,e in ipairs(self.sounds) do
   if e.key==key and not seen[e.call] then seen[e.call]=true; list[#list+1]=e.call end
  end
  return list
 end
 return c
end

test('vert interrompu par rouge',function()
 local c=scene(); c.lengths={restart=2.976,red=3.984}
 c:step(0); c.d.neutral=true; c.d.neutralMode='fcy'; c:run(1,1800)
 c.d.neutral=false; c.d.greenLeft=5; c:run(1801,1818)
 assert(c.voice.current.sense=='green')
 c.d.red=true; c:run(1819,2300)
 assert(c:count('red')==1 and c:count('restart')==1 and not Voice.find(c.voice,'restart'))
end)
test('rouge déjà présent et interruption en attente',function()
 local c=scene(); c.d.red=true
 c:step(0,true); assert(Voice.pending(c.voice,'red'))
 Spotter.interrupt(c.s); Voice.purge(c.voice,function() return true end,true)
 c:run(300,420); assert(c:count('red')==1)
 Spotter.interrupt(c.s); c:run(600,680); assert(c:count('red')==1)
end)
test('rouge coupé après le début du son',function()
 local c=scene(); c.d.red=true; c.lengths={red=3.3}; c:run(0,39)
 Spotter.interrupt(c.s); Voice.stop(c.voice)
 c:run(300,600); assert(c:count('red')==2)
end)
test('deux rouges distincts pendant une perte de liaison',function()
 local c=scene(); c.d.red=true; c.d.reds=1; c:run(0,120)
 Spotter.interrupt(c.s); Spotter.resync(c.s,true)
 c.d.reds=2; c:run(600,720)
 assert(c:count('red')==2)
end)
test('pause réelle sans progression de la simulation',function()
 for _,key in ipairs({'red','neutral','side:left'}) do
  local c=scene(); c:step(0)
  if key=='neutral' then c.d.neutral=true; c.d.neutralMode='vsc'
  elseif key=='red' then c.d.red=true
  else c.cars[1].x=2; c:step(.01,true) end
  c:step(.3,true); assert(Voice.pending(c.voice,key),key)
  Voice.purge(c.voice,function() return true end,false)
  c:run(19,100)
  assert(c:count(key)==1,key)
 end
end)
test('deux jaunes en moins de trois secondes',function()
 local c=scene(); c:step(0)
 c.d.zone=true; c:run(60,119)
 c.d.zone=false; c:run(120,143); assert(c.voice.current.key=='zoneGreen')
 c.d.zone=true; c.d.zoneDouble=true; c:run(144,260)
 assert(c:count('zone')==2 and c.sounds[3].sense=='yellow2')
 assert(c.sounds[2].cut==144/60)
end)
-- Essais du 22/12/2026 à Spa : jaune, double jaune puis jaune dits coup sur coup.
test('double jaune aussitôt, retour au simple après une seconde',function()
 local c=scene(); c.lengths={zone=.5}; c:step(0)
 c.d.zone=true; c:run(60,65)
 c.d.zoneDouble=true; c:run(66,71)
 c.d.zoneDouble=false; c:run(72,77)
 c.d.zoneDouble=true; c:run(78,200)
 assert(c:count('zone')==2,'aller-retour court redit')
 assert(c.sounds[1].sense=='yellow' and c.sounds[2].sense=='yellow2')
 c.d.zoneDouble=false; c:run(201,250)
 assert(c:count('zone')==2,'simple dit avant une seconde')
 c:run(251,330)
 assert(c:count('zone')==3 and c.sounds[3].sense=='yellow' and c.sounds[3].at>=261/60-1e-9)
 c.d.zone=false; c:run(331,400)
 c.d.zone=true; c.d.zoneDouble=false; c:run(401,460)
 assert(c:count('zone')==4 and c.sounds[#c.sounds].sense=='yellow')
end)
test('delta réarmé après trois secondes positives',function()
 local c=scene(); c.cfg.deltaVoice=true; c:step(0)
 c.d.deltaOn=true; c.d.deltaValue=-.2; c:run(360,389)
 c.d.deltaValue=.25; c:run(390,599)
 c.d.deltaValue=-.7; c:run(600,690)
 assert(c:count('delta')==2 and c.sounds[2].sense=='deltaNeg' and c.sounds[2].at==10)
end)
test('delta négatif perdu pendant une purge',function()
 local c=scene(); c.cfg.deltaVoice=true; c:step(0)
 c.d.deltaOn=true; c.d.deltaValue=-.6; c:step(.1,true)
 Voice.stop(c.voice); c:run(60,180)
 assert(c:count('delta')==1)
end)
local function obstacleAndDelta(lead)
 local c=scene(); c.cfg.hazards=true; c.cfg.deltaVoice=true
 c.lengths={hazard=1.224,delta=4.512}
 c:step(0); c.d.deltaOn=true; c.d.deltaValue=-.2
 if lead>0 then c:step(1-lead); assert(c.voice.current.key=='delta') end
 local other=c.cars[1]
 other.x=-2; other.z=100; other.spline=.42; other.kmh=0
 c:step(1)
 local q=c.voice.current
 assert(q.key=='hazard' and q.sense:find('^passLeft') and c.sounds[#c.sounds].at==1)
 if lead>0 then assert(c.sounds[1].cut==1) end
 return c
end
test('obstacle à 100 m prioritaire sur le delta simultané ou en cours',function()
 for _,lead in ipairs({0,.05,.6}) do
  local c=obstacleAndDelta(lead)
  for k=1,420 do
   c.cars[1].z=100-50*k/60; c.me.spline=.4+.01*k/60
   c:step(1+k/60)
   assert(#c.voice.queue<=1)
   if k>=120 then assert(not Voice.find(c.voice,'hazard')) end
  end
  assert(c:count('delta')==(lead==.05 and 2 or 1))
  if lead<.5 then assert(c.voice.started.delta==3) end
 end
end)
test('delta interrompu et redevenu sans objet',function()
 for _,value in ipairs({false,0,.4}) do
  local c=obstacleAndDelta(.05)
  c:run(61,70); assert(Voice.pending(c.voice,'delta'))
  if value then c.d.deltaValue=value else c.d.deltaOn=false end
  c:step(71/60); assert(not Voice.find(c.voice,'delta'))
  c.me.spline=.421; c:run(72,360)
  assert(c:count('delta')==1)
 end
end)
test('côte à côte confirmé pendant le premier mot du delta',function()
 local c=scene(); c.cfg.deltaVoice=true; c.cars[1].x=2; c:step(0)
 c.d.deltaOn=true; c.d.deltaValue=-.5; c:run(12,30)
 assert(c.voice.current.key=='side:left' and c.sounds[1].key=='delta' and c.sounds[1].cut<=.27)
 assert(Voice.pending(c.voice,'delta'))
 c:run(31,190)
 assert(c:count('delta')==2 and c:count('side:left')==1)
end)
local function priorityOne(c,key,at)
 assert(Voice.say(c.voice,{role='spotter',prio=1,key=key,ttl=10,clips={key},once=key~='red' and key~='restart'},at))
end
local function radioAt(c,t)
 c.real=t; Voice.step(c.voice,t)
end
test('rouge et départ immédiats malgré le danger ou le côté',function()
 for _,signal in ipairs({'red','start','restart'}) do
  for _,alert in ipairs({'hazard','side:left','delta'}) do
   for _,started in ipairs({false,true}) do
    local c=scene()
    priorityOne(c,alert,0)
    if started then radioAt(c,0) end
    priorityOne(c,signal,.1); radioAt(c,.1)
    assert(c.voice.current.key==signal,signal..' après '..alert)
    priorityOne(c,'hazard',.2); radioAt(c,.2)
    assert(c.voice.current.key==signal)
    radioAt(c,1.2)
    assert(c.voice.done[signal] and c:count(signal)==1)
   end
  end
 end
end)
test('le côté réarmé après un rouge ne recoupe pas ce rouge',function()
 local c=scene(); c.lengths={red=2.616}; c.cars[1].x=2
 c:run(0,18); assert(c.voice.current.key=='side:left')
 c.d.red=true; c:run(19,220)
 assert(c:count('red')==1 and c.voice.done.red and c.voice.started.red==19/60)
end)
test('un nouveau côté interrompt le rouge au plus une fois',function()
 local c=scene(); c.lengths={red=2.616}; c.d.red=true; c:step(0)
 c.cars[1].x=2; c:run(1,85)
 assert(c:count('side:left')==1 and c:count('red')==2 and c.voice.current.replay)
 c.cars[2].x=-2; c:run(86,260)
 assert(c.voice.done.red and c:count('red')==2)
end)
test('aucune reprise si le dernier mot se termine à l’arrivée du côté',function()
 local c=scene()
 assert(Voice.say(c.voice,{role='spotter',key='neutral',prio=1,clips={'sc'}},0))
 radioAt(c,0); priorityOne(c,'side:right',1); radioAt(c,1); radioAt(c,3)
 assert(c:count('neutral')==1 and c.voice.done.neutral==1 and c.voice.done['side:right'])
end)
test('une file saturée ne chasse ni le rouge ni le départ',function()
 for _,signal in ipairs({'red','start'}) do
  local c=scene(); priorityOne(c,signal,0)
  for i=1,11 do priorityOne(c,'other'..i,0) end
  priorityOne(c,'hazard',.1); radioAt(c,.1)
  assert(c.voice.current.key==signal)
 end
end)
test('annonce expirée ne coupe rien',function()
 local c=scene(); local v=c.voice
 Voice.say(v,{role='engineer',prio=3,key='valid',clips={'first'}},0); Voice.step(v,0)
 Voice.say(v,{role='spotter',prio=1,key='stale',clips={'late'},ttl=.1},0)
 c.real=.3; Voice.step(v,.3)
 assert(v.current.key=='valid' and #v.queue==0 and not v.last.stale and not c.sounds[1].cut)
end)
test('la neutralisation précède le box simultané',function()
 local c=scene(); c:step(0)
 c.d.neutral=true; c.d.neutralMode='sc'; c.d.safetyPhase='call'; c:step(1,true)
 Voice.say(c.voice,{role='engineer',key='boxNeutral',prio=1,clips={'box'}},1)
 Voice.step(c.voice,1); assert(c.voice.current.key=='neutral')
end)
test('journal réinitialisé sans perte de l’historique',function()
 local c=scene(); c.d.red=true; c:step(0)
 Voice.reset(c.voice)
 assert(c.voice.logStartSerial==1 and #c.voice.log==1 and not c.voice.current)
end)

test('recouvrement brut à 35 km/h',function()
 local c=scene(); local other=c.cars[1]; other.x=2
 c:run(0,59); other.z=-9
 c.d.zone=true; c.lengths={zone=2}; c:run(60,106)
 assert(Voice.pending(c.voice,'side:clear'))
 c.me.kmh=35; other.z=0; c:run(107,240)
 assert(c:count('side:clear')==0 and c.s.prox.rawLeft)
end)
test('retour avant confirmation et pont',function()
 local c=scene(); local other=c.cars[1]; other.x=2; other.y=10
 c:run(0,45); assert(not c.s.prox.left and c:count('side:left')==0)
 other.y=0; c:run(46,125)
 other.z=-12; c:run(126,168)
 assert(c.voice.current.key=='side:clear')
 other.z=0; c:step(169/60)
 assert(c.s.prox.rawLeft and not c.s.prox.left and not Voice.find(c.voice,'side:clear'))
end)
test('rappel latéral pendant la libération',function()
 local c=scene(); c.cars[1].x=2; c:run(0,215)
 c.cars[1].z=-15; c:run(216,300)
 assert(c:count('side:stillLeft')==0)
end)
test('SuperHUD et rôle coupé conservent le radar visuel',function()
 local c=scene(); c.cars[1].x=2; c.superhudRadar=true
 c:run(0,30); assert(c.s.proxAvailable and c.s.prox.left and c:count('side:left')==0)
 c.cfg.spotterOn=false; c.superhudRadar=false; c.cars[1].x=-2
 c:run(31,130); assert(c.s.prox.right and not c.s.prox.left and #c.sounds==0)
 c.cfg.spotterOn=true; c:run(131,170); assert(c:count('side:right')==1)
 c.me.pitlane=true; c:step(3); assert(not c.s.proxAvailable and not c.voice.current)
end)
test('alerte d’approche rétractée au freinage',function()
 local c=scene(); local a=c.cars[1]
 a.x=2; a.z=-15; a.kmh=200
 c:run(0,20); assert(c.voice.current.key=='side:incoming')
 c.F.me.brake=.8; c:step(.4); assert(not Voice.find(c.voice,'side:incoming'))
end)
test('danger prioritaire et ordre immédiat, quel que soit l’indice',function()
 for i=1,2 do
  local c=scene(); c.cfg.hazards=true; local j=3-i
  c.cars[i].x=2; c.cars[i].z=100; c.cars[i].spline=.42; c.cars[i].kmh=0
  c.cars[j].x=-15; c.cars[j].spline=.51; c.cars[j].kmh=0
  c:step(0)
  assert(c.s.haz.target.i==i and not c.s.haz.said[j])
  assert(c.sounds[1].path:find('200_go_right',1,true))
  c.me.spline=.421; c:step(2.1)
  assert(c.s.haz.target.i==j and c.sounds[1].cut==2.1)
 end
end)
test('pas d’ordre vers un autre obstacle',function()
 local c=scene(); c.cfg.hazards=true
 for i=1,2 do c.cars[i].x=i==1 and 2 or -2; c.cars[i].z=100; c.cars[i].spline=.42; c.cars[i].kmh=0 end
 c:step(0); assert(not c.voice.current.sense:find('pass'))
end)
-- Essais du 22/12/2026 à Spa : tête-à-queue dit dix fois en 2,5 s, chaque annonce coupant la précédente.
test('tête-à-queue qui change de côté : une seule annonce, entière',function()
 local c=scene(); c.cfg.hazards=true; c.lengths={hazard=.5}
 local a=c.cars[1]; a.spline=.45; a.z=250; a.kmh=60; a.x=3
 local lc=c.link.cars[1]; lc.incident=true; lc.spin=true; lc.onTrack=true
 for k=0,300 do
  if k%12==0 then a.x=(k/12)%3==0 and 3 or (k/12)%3==1 and -3 or 0 end
  c:step(k/60)
 end
 local calls=c:calls('hazard')
 assert(#calls==1 and calls[1].completed and not calls[1].dropped)
end)
test('voiture passée du côté indiqué : une correction, une seule',function()
 local c=scene(); c.cfg.hazards=true; c.lengths={hazard=1}
 local a=c.cars[1]; a.spline=.44; a.z=200; a.kmh=0; a.x=3
 c:run(0,20)
 local calls=c:calls('hazard')
 assert(#calls==1 and calls[1].sense:find('^passRight'))
 a.x=-3; c:run(21,50)
 assert(#c:calls('hazard')==1,'côté pas encore tenu')
 c:run(51,80)
 calls=c:calls('hazard')
 assert(#calls==2 and calls[1].dropped and calls[2].sense:find('^passLeft'))
 a.x=3; c:run(81,400)
 assert(#c:calls('hazard')==2)
end)
test('voitures arrêtées au même endroit : une annonce pour l’incident',function()
 local c=scene(); c.cfg.hazards=true; c.lengths={hazard=.5}
 local a,b=c.cars[1],c.cars[2]; a.spline=.44; b.spline=.4412; a.z=200; b.z=206; a.x=0; b.x=0
 for k=0,600 do
  local flip=math.floor(k/12)%2==0
  a.kmh=flip and 0 or 10; b.kmh=flip and 10 or 0
  c:step(k/60)
 end
 local calls=c:calls('hazard')
 assert(#calls==1 and calls[1].completed and not calls[1].dropped)
 assert(c.s.haz.said[1] and c.s.haz.said[2])
end)
test('file arrêtée derrière l’accident pendant son annonce : rien de plus',function()
 local c=scene(); c.cfg.hazards=true; c.lengths={hazard=.5}
 local a,b=c.cars[1],c.cars[2]; a.spline=.45; a.z=250; a.kmh=60; a.x=0; b.spline=.46; b.z=300; b.kmh=180; b.x=0
 local lc=c.link.cars[1]; lc.incident=true; lc.spin=true; lc.onTrack=true
 c:run(0,20); b.kmh=0; c:run(21,600)
 local calls=c:calls('hazard')
 assert(#calls==1 and calls[1].completed and c.s.haz.said[2])
end)
test('ordre devenu faux pendant l’annonce : redit une fois sans l’ordre, l’autre voiture annoncée',function()
 local c=scene(); c.cfg.hazards=true; c.lengths={hazard=1}
 local a,b=c.cars[1],c.cars[2]; a.spline=.44; a.z=200; a.x=3; a.kmh=0
 b.spline=.444; b.z=220; b.x=-3; b.kmh=180
 c:run(0,20); b.kmh=0; c:run(21,400)
 local calls=c:calls('hazard')
 assert(#calls==3 and calls[1].sense:find('^passRight') and calls[1].dropped)
 assert(not calls[2].sense:find('pass') and calls[2].completed and calls[3].sense:find('onRight'))
 for _,e in ipairs(c.sounds) do
  if e.call==calls[1] and e.cut then assert(e.cut>=21/60+.6-1e-9,'coupée avant d’être tenue') end
 end
end)
test('voiture d’un autre côté plus loin : annoncée après, l’ordre gardé',function()
 local c=scene(); c.cfg.hazards=true; c.lengths={hazard=1}
 local a,b=c.cars[1],c.cars[2]; a.spline=.44; a.z=200; a.x=3; a.kmh=0
 b.spline=.456; b.z=280; b.x=-3; b.kmh=180
 c:run(0,20); b.kmh=0; c:run(21,400)
 local calls=c:calls('hazard')
 assert(#calls==2 and calls[1].sense:find('^passRight') and calls[1].completed and calls[2].sense:find('onRight'))
end)
test('tête-à-queue puis arrêt de la même voiture : une seule annonce',function()
 for _,turn in ipairs({10,90}) do
  local c=scene(); c.cfg.hazards=true; c.lengths={hazard=.5}
  local a=c.cars[1]; a.spline=.45; a.z=250; a.kmh=60; a.x=3
  local lc=c.link.cars[1]; lc.incident=true; lc.spin=true; lc.onTrack=true
  c:run(0,turn); lc.spin=false; a.kmh=0; c:run(turn+1,600)
  local calls=c:calls('hazard')
  assert(#calls==1 and calls[1].completed,'arrêt après '..turn..' images')
 end
end)
-- Essais du 22/12/2026 au Red Bull Ring : arrêt sans trafic resté muet, puis « attends » entendu seul, sans sa raison.
test('joueur arrêté sans trafic : la première attente dit pourquoi',function()
 local c=scene(); c.emergency.moved=true; c.me.kmh=0; c.lengths={stranded=.5}
 local b=c.cars[1]
 local k=0
 local function frames(n) for _=1,n do k=k+1; c:em(k/60) end end
 frames(240)
 assert(c.emergency.stranded and c:count('stranded')==0)
 b.spline=.385; frames(60)
 b.spline=.6; frames(400)
 b.spline=.385; frames(60)
 local calls=c:calls('stranded')
 assert(#calls==3 and calls[1].sense=='stoppedYou' and calls[2].sense=='goNow' and calls[3].sense=='waitTraffic')
end)
test('voiture du joueur conduite par l’IA : ni guidage ni reprise',function()
 local c=scene(); c.emergency.moved=true; c.me.kmh=0; c.me.ai=true
 c.cars[1].spline=.385
 for k=1,600 do c:em(k/60) end
 assert(not c.emergency.stranded and c:count('stranded')==0)
 c.me.ai=false
 for k=601,900 do c:em(k/60) end
 assert(c.emergency.stranded and c:calls('stranded')[1].sense=='stoppedYou')
end)
-- Essais du 22/12/2026 : pilote automatique de CSP, chaque tour repartait valide sur la ligne puis invalidé.
test('coupe de piste : jamais quand l’IA conduit la voiture du joueur',function()
 for _,ai in ipairs({false,true}) do
  local c=scene(); c.me.ai=ai; c.F.me.lapValid=true; c.F.me.cuts=0
  local t=0
  for _=1,3 do
   c.F.me.lapValid=true; c:step(t); t=t+1/60
   c.F.me.lapValid=false; c:run(math.floor(t*60),math.floor(t*60)+300); t=t+5.1
  end
  assert(#c:calls('limits')==(ai and 0 or 3),'IA au volant : '..tostring(ai))
 end
end)
test('danger purgé avant lecture et réarmé',function()
 local c=scene(); c.cfg.hazards=true; c.cars[1].kmh=0; c.cars[1].spline=.43
 c:step(0,true); Voice.stop(c.voice); Spotter.interrupt(c.s)
 c:step(1); assert(c:count('hazard')==1)
end)
test('avertissement arrière retiré à la diffusion si la voiture est passée',function()
 local c=scene(); c.F.isRace=false; c.cfg.fasterBehind=true; c.me.kmh=5
 c.cars[1].spline=.38; c:step(0,true)
 assert(Voice.pending(c.voice,'fasterBehind'))
 c.cars[1].spline=.42; c:step(.5)
 assert(not Voice.find(c.voice,'fasterBehind') and c:count('fasterBehind')==0)
end)
test('sortie des stands devenue occupée',function()
 local c=scene(); c.s.exitSpline=.42; c.me.pitlane=true; c.me.inPit=true; c.me.kmh=0
 c:step(0); c.me.inPit=false; c.me.kmh=60; c:step(.2)
 assert(c.voice.current.sense=='pitExitClear')
 c.cars[1].spline=.36; c:step(.4)
 assert(c.voice.current.sense=='pitExitTraffic')
 c.me.pitlane=false; c:step(.6)
 assert(not Voice.find(c.voice,'pitExit'))
end)
test('avis ponctuel survenu pendant une interruption',function()
 local c=scene(); c:step(0)
 Spotter.interrupt(c.s)
 c.d.messageId=1; c.d.messageKind='rollGreen'; c:step(15)
 assert(not Voice.find(c.voice,'start'))
end)
test('un nouveau bleu en continu change de cible',function()
 local c=scene(); c:step(0)
 local function set(car,kind,stage,t)
  c.side.traffic={live=true,value={blue=kind,car=car,stage=stage},at=t}
  c.side.now=t; c.d.panelDecided='blue'; c:step(t)
 end
 set(1,'class','advise',1); assert(c.voice.current.sense=='blueClass')
 set(2,'lap','order',1.5); assert(c.voice.current.sense=='blue')
end)
test('deux crevaisons séparées par une réparation',function()
 local c=scene(); c.F.me.tyres[1].blown=true; c:em(1); c:em(3)
 c.F.me.tyres[1].blown=false; c:em(20)
 c.F.me.tyres[2].blown=true; c:em(38.3); c:em(42)
 assert(c:count('puncture')==2)
end)
test('vibreur suivi d’un vrai contact',function()
 local c=scene()
 for k=0,240 do
  c.F.me.hit=k==60 and 0 or k==120 and 2 or -1
  c.me.kmh=k>=120 and 150 or 180; c:em(k/60)
 end
 assert(c:count('contact')==1)
end)
test('ordre de repartir retiré sous rouge',function()
 local c=scene(); c.emergency.moved=true; c.me.kmh=5
 local lc=c.link.cars[0]; lc.spin=true; lc.incident=true
 c:em(1); assert(c.voice.current.sense=='spunClear')
 c.d.red=true; c:em(1.2)
 assert(not Voice.find(c.voice,'stranded') and not c.emergency.stranded)
end)
test('bilan après interruption sans inventer de choc',function()
 for _,rise in ipairs({0,35}) do
  local c=scene(); c:em(0); c.F.me.hit=2; c:em(.1)
  Emergency.interrupt(c.emergency); Emergency.interrupt(c.emergency)
  c.F.me.hit=-1; c.F.me.damage[1]=rise; c.me.kmh=110; c:em(4); c:em(5)
  assert(c:count('contact')==0 and c:count('damage')==(rise>0 and 1 or 0))
 end
end)
test('crevaison persistante et roue momentanément illisible',function()
 local c=scene(); c.F.me.tyres[1].blown=true; c:em(0); c:em(2)
 Emergency.interrupt(c.emergency)
 c.F.me.wheelsValid=false; c.F.me.tyres[1].blown=false; c:em(3)
 c.F.me.wheelsValid=true; c.F.me.tyres[1].blown=true; c:em(4)
 assert(c:count('puncture')==1)
end)
test('arrêt de secours et rappel tardif sans nouveau front',function()
 local c=scene(); local plan={ok=true,optimal=8}
 c.strategist=function() return {ready=true,plan=plan} end
 c.d.pitState='pending'; c:step(0)
 c.d.pitState='open'; c.d.pitDue=1; c.d.pitOpen=.2; c.d.pitClose=.8; c.d.pitPosition=.3; c.d.pitRemind=true
 c:step(1,true); assert(Voice.find(c.voice,'pitCall').role=='engineer')
 c.d.pitPosition=.75; plan.mandatoryLost=true; c:step(2,true)
 assert(Voice.find(c.voice,'pitCall').sense=='pitClosing')
 c.d.pitsClosed=true; c:step(2.1,true); assert(not Voice.find(c.voice,'pitCall'))
 c.d.pitsClosed=false; c:step(2.2,true); assert(Voice.find(c.voice,'pitCall').sense=='pitClosing')
 c.me.pitlane=true; c:step(2.3,true); assert(not Voice.find(c.voice,'pitCall'))
end)
test('arrêt obligatoire prévu au deuxième arrêt',function()
 local c=scene()
 local t={ready=true,plan={ok=true,optimal=5,mandatoryLap=9,window={4,6}}}
 c.strategist=function() return t end
 c.d.pitState='pending'; c:step(0)
 c.d.pitState='open'; c.d.pitDue=1; c:step(1,true)
 assert(Voice.find(c.voice,'pitCall').sense=='pitOpen' and not t.announcedWindow)
end)
test('premier passage AILineStudio avant les écarts en direct',function()
 local c=scene(); c.cfg.gaps=true; c.cfg.gapEvents=true; c.cfg.markers=true; c.cfg.gapEvery=4
 c.me.position=2; c.cars[1].position=1
 c.F.lap0=1; c.me.laps=2 -- Un tour de formation et un tour de course terminés.
 c.markers=require('src/markers').new()
 c.markers.list={{kind='blind',pos=.45}}
 local original=Timing.gap
 Timing.gap=function(_,i) return i==1 and .45 or 4,0 end
 c:step(0,true)
 local blind=Voice.pending(c.voice,'marker:blind:0.4500')
 local early=Voice.pending(c.voice,'inSecond')
 c.me.laps=3; c:step(1,true)
 Timing.gap=original
 assert(blind and not early and Voice.pending(c.voice,'inSecond'))
end)
test('aucune attaque pendant l’économie',function()
 local c=scene(); c.cfg.gaps=true; c.me.position=2; c.cars[1].position=1
 c.strategist=function() return {saving=true} end
 local original=Timing.gap
 Timing.gap=function(_,i) return i==1 and .45 or 4,0 end
 c:run(0,180)
 Timing.gap=original
 assert(c:count('inSecond')==0 and c:count('clearBehind')==0)
end)
test('horloge du stationnement indépendante de la caméra',function()
 local c=scene(); local st=Spectator.new()
 c.me.pitlane=true; c.me.kmh=0; Spectator.target(st,c.F,c.cfg,0)
 c.F.focus=1; Spectator.target(st,c.F,c.cfg,15)
 assert(Spectator.target(st,c.F,c.cfg,17.1)==1)
 c.F.focus=0; c.me.kmh=50; Spectator.target(st,c.F,c.cfg,20)
 c.F.focus=1; c.me.kmh=0; Spectator.target(st,c.F,c.cfg,21)
 assert(Spectator.target(st,c.F,c.cfg,24)==-1)
end)
test('préférences de la voiture regardée',function()
 local c=scene(); local st=Spectator.new()
 c.cfg.positionCalls=false; c.cfg.gaps=false; c.cfg.boxCalls=false; c.cfg.strategyOn=false
 Spectator.step(st,c,1,c.s)
 c.link.cars[1].called=true; c.now=1; c.real=1; Spectator.step(st,c,1,c.s)
 assert(#c.voice.queue==0)
end)
test('damier et bilan du joueur après la radio caméra',function()
 local c=scene(); local st=Spectator.new()
 c.F.focus=1; c.me.ai=true
 Spectator.step(st,c,1,c.s)
 Voice.step(c.voice,0)
 assert(c.voice.current and c.voice.current.cam)
 c.me.finished=true; c.d.finished=true; c.d.finalPosition=1; c.now=1; c.real=1
 assert(Spectator.target(st,c.F,c.cfg,1)==-1)
 Spectator.step(st,c,-1,c.s)
 Voice.say(c.voice,{role='engineer',key='box',prio=1,clips={'box'}},1)
 Spotter.finish(c.s,c); Voice.step(c.voice,1)
 assert(not c.voice.current.cam and c.voice.current.key=='chequered')
 Voice.say(c.voice,{role='engineer',key='debrief',prio=3,clips={'debrief'},ttl=20},1)
 for k=61,360 do c.real=k/60; Spotter.finish(c.s,c); Voice.step(c.voice,c.real) end
 assert(c:count('box')==0 and c:count('debrief')==1)
end)
test('liaison interrompue pendant 14,7 s sans écart du tour précédent',function()
 local t=Timing.new()
 local function sample(k)
  local now=k/10
  for i=0,1 do
   local pos=(now-3*i)/100
   Timing.update(t,i,pos%1,math.floor(pos),now,true)
  end
 end
 for k=0,1200 do sample(k) end
 assert(math.abs(Timing.gap(t,0,1,120)-3)<.01)
 Timing.interrupt(t); Timing.interrupt(t); sample(1347)
 assert(Timing.gap(t,0,1,134.7)==nil and Timing.trackGap(t,0,1,134.7)==nil)
 for k=1348,1390 do sample(k) end
 assert(math.abs(Timing.gap(t,0,1,139)-3)<.01)
end)
test('replacement ou télémétrie interrompue invalident les passages',function()
 for _,kind in ipairs({'time','jump','invalid','back'}) do
  local t=Timing.new()
  Timing.update(t,0,.2,0,1,true); Timing.update(t,0,.22,0,2,true)
  assert(Timing.passedAt(t,0,.21))
  if kind=='invalid' then Timing.update(t,0,.22,0,2.1,false) end
  Timing.update(t,0,kind=='jump' and .6 or .23,0,kind=='time' and 17 or kind=='back' and 1 or 2.2,true)
  assert(not Timing.passedAt(t,0,.21),kind)
 end
end)
-- Essai du 23/12/2026 (journal de 13:16) : écarts, position, « dans la seconde » coupés quatre fois en 25 s par le côte
-- à côte et la voiture qui arrive. Une annonce de niveau 3 attend le calme ; une alerte coupe toujours aussitôt.
local function queue(c,key,at,opt)
 opt=opt or {}
 assert(Voice.say(c.voice,{role=opt.role or 'engineer',prio=opt.prio or 3,key=key,ttl=opt.ttl or 6,clips={key},kind=opt.kind},at))
end
local function soundsOf(c,key)
 local list={}
 for _,e in ipairs(c.sounds) do if e.key==key then list[#list+1]=e end end
 return list
end
-- Le port arrête aussi un clip fini (h.cut à sa fin) : coupé seulement avant la fin du clip.
local function cutShort(e) return e.cut~=nil and e.cut<e.untilAt-1e-6 end
local function timeline(c)
 local out={}
 for _,e in ipairs(c.sounds) do out[#out+1]=string.format('%s %.2f-%.2f%s',e.key,e.at,e.untilAt,cutShort(e) and (' coupé %.2f'):format(e.cut) or '') end
 return table.concat(out,' | ')
end
local function radioRun(c,a,b,events)
 for k=a,b do
  if events and events[k] then events[k]() end
  radioAt(c,k/60)
 end
end
test('aucune annonce de niveau 3 pendant le côte à côte, dite au calme',function()
 local c=scene(); c.lengths={pos=2}; c:run(0,30)
 local events={}
 c.voice.onEvent=function(kind,item,why) events[#events+1]=kind..' '..tostring(item.key)..' '..tostring(why) end
 c.cars[1].x=2; c:run(31,60)
 assert(c:count('side:left')==1)
 queue(c,'pos',1,{ttl=10}); c:run(61,300)
 assert(#soundsOf(c,'pos')==0,'annonce commencée pendant le côte à côte')
 c.cars[1].x=50; c:run(301,660)
 local clear=soundsOf(c,'side:clear')[1]
 local pos=soundsOf(c,'pos')
 assert(clear and #pos==1 and not cutShort(pos[1]),'annonce perdue ou coupée : '..timeline(c))
 assert(table.concat(events,'|'):find('stopped side:stillLeft cancel',1,true),'arrêt en cours non signalé')
 assert(pos[1].at>=clear.untilAt+c.voice.calm-1e-6 and pos[1].at<=clear.untilAt+c.voice.calm+.1,'pas de calme après « dégagé »'..' : '..timeline(c))
end)
test('coupée par le côte à côte : jamais reprise avant le calme, jamais coupée deux fois',function()
 for _,ttl in ipairs({6,15}) do
  local c=scene(); c.lengths={gaps=3}; c:run(0,29)
  local replays=0
  c.voice.onEvent=function(kind,item) if kind=='replay' and item.key=='gaps' then replays=replays+1 end end
  queue(c,'gaps',.5,{role='spotter',ttl=ttl}); c:run(30,60)
  assert(c.voice.current and c.voice.current.key=='gaps')
  c.cars[1].x=2
  local overlapAt
  for k=61,180 do c:step(k/60); if not overlapAt and c.s.prox.left then overlapAt=k/60 end end
  local left=soundsOf(c,'side:left')[1]
  assert(left and math.abs(left.at-overlapAt)<1e-6,'côte à côte retardé')
  c.cars[1].x=50; c.cars[2].x=-2; c.cars[2].z=0; c:run(181,300)
  assert(c:count('side:right')==1 and #soundsOf(c,'gaps')==1,'reprise en pleine circulation'..' : '..timeline(c))
  c.cars[2].x=100; c:run(301,1000)
  local gaps=soundsOf(c,'gaps')
  local cuts=0; for _,g in ipairs(gaps) do if cutShort(g) then cuts=cuts+1 end end
  assert(cuts==1,'coupée plus d’une fois'..' : '..timeline(c))
  if ttl==6 then assert(#gaps==1,'reprise périmée dite'..' : '..timeline(c))
  else
   assert(replays==1,'reprise non signalée')
   assert(#gaps==2 and not cutShort(gaps[2]),'reprise perdue'..' : '..timeline(c))
   local last=0; for _,e in ipairs(c.sounds) do if e.key:sub(1,5)=='side:' then last=math.max(last,e.untilAt) end end
   assert(gaps[2].at>=last+c.voice.calm-1e-6,'reprise sans calme'..' : '..timeline(c))
  end
 end
end)
test('ordre de l’ingénieur coupé par le spotter : redit au calme, deux fois au plus',function()
 local c=scene(); c.lengths={box=2}
 local function alert(key) return function() queue(c,key,c.real,{role='spotter',prio=2,ttl=3}) end end
 radioRun(c,0,900,{[0]=function() queue(c,'box',0,{prio=2,ttl=15}) end,[36]=alert('zoneA'),[250]=alert('zoneB'),[470]=alert('zoneC')})
 local box=soundsOf(c,'box')
 assert(#box==3 and cutShort(box[3]),'reprises du box : '..timeline(c))
 for k=2,3 do
  local prev=soundsOf(c,k==2 and 'zoneA' or 'zoneB')[1]
  assert(box[k].at>=prev.untilAt+c.voice.calm-1e-6,'box repris sans calme'..' : '..timeline(c))
 end
 assert(#c.voice.queue==0 and not c.voice.current,'box redit sans fin'..' : '..timeline(c))
end)
test('annonce qui peut attendre : dite avant la fin de sa validité malgré la circulation',function()
 local c=scene(); c.lengths={fuel=1}; c.cars[1].x=2; c:run(0,60)
 queue(c,'fuel',1,{ttl=15}); c:run(61,1000)
 local fuel=soundsOf(c,'fuel')
 assert(#fuel==1 and fuel[1].at>=1+15-2-1e-6 and fuel[1].at<=16,'carburant : '..tostring(fuel[1] and fuel[1].at))
 local c2=scene(); c2.cars[1].x=2; c2:run(0,60)
 queue(c2,'gaps',1,{role='spotter',ttl=6}); c2:run(61,600)
 assert(#soundsOf(c2,'gaps')==0,'information d’un instant dite en pleine circulation'..' : '..timeline(c2))
 local c3=scene(); c3.lengths={fuel=3}; c3:run(0,29)
 queue(c3,'fuel',.5,{ttl=15}); c3:run(30,45)
 c3.cars[1].x=2; c3:run(46,1100)
 local f3=soundsOf(c3,'fuel')
 assert(#f3==1 and cutShort(f3[1]),'reprise coupée une deuxième fois : '..timeline(c3))
 local c4=scene(); c4.cars[1].x=2; c4:run(0,60)
 queue(c4,'position',1,{ttl=15}); c4:run(61,1100)
 assert(#soundsOf(c4,'position')==0,'position dite en pleine circulation : '..timeline(c4))
end)
test('annonce sur la voiture proche : seulement après l’alerte, malgré la circulation',function()
 local c=scene(); c.cars[1].x=2; c:run(0,60)
 queue(c,'backmarker',1,{role='spotter',ttl=5}); c:run(61,400)
 local b=soundsOf(c,'backmarker')
 local left=soundsOf(c,'side:left')[1]
 assert(#b==1 and b[1].at>=left.untilAt+c.voice.calm-1e-6 and b[1].at<=left.untilAt+c.voice.calm+.1,'retardataire : '..timeline(c))
end)
test('tour de formation : l’ingénieur n’est pas retenu par les deux colonnes',function()
 local c=scene(); c.d.standing='form'; c.cars[1].x=2; c:run(0,60)
 queue(c,'pos',1,{ttl=10}); c:run(61,400)
 local pos=soundsOf(c,'pos')
 local left=soundsOf(c,'side:left')[1]
 assert(#pos==1 and pos[1].at<=(left and left.untilAt or 1)+c.voice.calm+.1,'formation : '..timeline(c))
end)
test('écart qui oscille autour d’une seconde : la phrase commencée finit',function()
 local original=Timing.gap
 local ok,err=pcall(function()
  for _,late in ipairs({1.2,1.6}) do
   local c=scene(); c.cfg.gaps=true; c.lengths={heInSecond=2}
   c.me.position=2; c.cars[1].position=1
   local gb=.8
   Timing.gap=function(_,i) if i==1 then return 4,0 end return gb,0 end
   local he
   for k=0,600 do c:step(k/60); he=soundsOf(c,'heInSecond')[1]; if he then break end end
   assert(he and c.voice.current and c.voice.current.key=='heInSecond','annonce absente : '..timeline(c))
   gb=late
   local k0=math.floor(c.real*60+.5)
   c:run(k0+1,k0+200)
   if late<1.4 then assert(not cutShort(he),'coupée par un écart de '..late..' s : '..timeline(c))
   else assert(cutShort(he),'gardée malgré un écart de '..late..' s : '..timeline(c)) end
  end
 end)
 Timing.gap=original
 assert(ok,err)
end)
test('alerte du spotter coupée redite aussitôt, essai de la voix jamais retenu',function()
 local c=scene(); c.lengths={zone=2}; c:run(0,29)
 queue(c,'zone',.5,{role='spotter',prio=2,ttl=8}); c:run(30,45)
 c.cars[1].x=2; c:run(46,200)
 local left=soundsOf(c,'side:left')[1]
 local zone=soundsOf(c,'zone')
 assert(#zone==2 and cutShort(zone[1]) and zone[2].at<=left.untilAt+.05,'jaune repris en retard'..' : '..timeline(c))
 c:run(201,260); assert(c.s.prox.left and not c.voice.current)
 queue(c,'voiceTest',c.real,{kind='test'}); c:step(261/60)
 assert(#soundsOf(c,'voiceTest')==1,'essai de la voix retenu'..' : '..timeline(c))
end)
print(string.format('Radio : %d scénarios validés',passed))
