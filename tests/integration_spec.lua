-- Intégration sur l'hôte CSP factice (tests/host.lua) : AdvancedIA factice qui publie avec son vrai pont
-- (src/bridge.lua, et le constructeur de structure de docs/PONT_ACADVANCEDIA.md), SpotterEngineer.lua réel, course
-- simulée de six voitures ; fenêtre de réglages et trois overlays dessinés. Variables données par tests/run.py :
-- HOST (hôte), VOX (clips présents), DOC_BRIDGE (code du raccordement d'applier.lua), APP_SOURCE (SpotterEngineer.lua),
-- APP_MANIFEST (manifest.ini de l'app).
local H=HOST
local T={}
local check=require('tests/helpers').check
local Bridge=require('aai/bridge')
local Layout=require('src/bridge_layout')
local PI=math.pi
local L=4000; local R=L/(2*PI)
-- AdvancedIA factice installé sous name (dossier et script principal du même nom, comme CSP), version release.
local function installAai(name,withBridge,release)
 local aai=H.appsDir..'/'..name
 H.files[aai..'/manifest.ini']='[ABOUT]\nNAME='..name..'\nVERSION='..release..'\n'
 H.files[aai..'/'..name..'.lua']=withBridge and "local Bridge=require('src/bridge')" or '-- sans pont'
 H.files[aai..'/src/bridge.lua']='x'; H.files[aai..'/src/bridge_layout.lua']='x'
end
local function setup(withBridge)
 H.files={}
 installAai('AdvancedIA',withBridge,'Beta 1.49')
 for _,rel in ipairs(VOX) do H.files[H.appsDir..'/SpotterEngineer/vox/'..rel]='mp3' end
 H.files[H.appsDir..'/SpotterEngineer/sounds/radio.wav']='wav'
 for k,v in pairs(H.preFiles or {}) do H.files[k]=v end
 H.files[H.appsDir..'/SpotterEngineer/manifest.ini']=APP_MANIFEST
 for k,v in pairs(H.extraFiles or {}) do H.files[k]=v end
 H.files[H.appsDir..'/SpotterEngineer/icon_v2.png']='png'; H.images=0; H.windows=0; H.windowIds={}; H.audio={}; H.minEngine=1
 H.shared={}; H.played={}; H.logs={}; H.clock=0; H.texts={}; if not H.keepStorage then H.storage={} end; H.desktop=H.startDesktop or 0
 for k in pairs(script) do script[k]=nil end
end
-- Raccordement d'applier.lua (texte du document), avec ses dépendances locales.
-- source : code de bridgeOpen à tester (celui du document par défaut, ou celui installé dans AdvancedIA).
local function aaiPort(source)
 local chunk=assert(load('local M={}; local function callable(f) return type(f)=="function" end\n'..(source or DOC_BRIDGE)..'\nreturn M','@AdvancedIA bridgeOpen'))
 return chunk()
end
local bridgeSource=nil
local function car(i,progress,speed,lateral)
 local th=2*PI*(progress%1)
 local lx,lz=-math.sin(th),math.cos(th)
 local ox,oz=math.cos(th),math.sin(th)
 return {isConnected=true,isActive=true,position=vec3(R*math.cos(th)+lateral*ox,0,R*math.sin(th)+lateral*oz),look=vec3(lx,0,lz),
  speedKmh=speed*3.6,splinePosition=progress%1,lapCount=math.floor(progress),racePosition=1,isInPitlane=false,isInPit=false,
  lapTimeMs=0,previousLapTimeMs=0,bestLapTimeMs=0,isAIControlled=i>0,isUserControlled=i==0,isRetired=false,isRaceFinished=false,
  flashingLightsActive=false,aabbSize=vec3(1.9,1.2,4.6),fuel=0,maxFuel=100,fuelPerLap=0,fuelMap=0,fuelMaps=1,brakeBias=0.56,
  hasUserBrakeBias=true,compoundIndex=0,gas=1,brake=0,gear=4,drsPresent=false,drsAvailable=false,drsActive=false,kersPresent=false,
  kersCharge=0,p2pStatus=0,p2pActivations=0,wheelsOutside=0,isLapValid=true,lapCutsCount=0,engineLifeLeft=1000,gearboxDamage=0,
  currentSector=0,currentPenaltyType=0,damage={[0]=0,0,0,0,0},wheels={}}
end
local function engine(count)
 local frame={count=count,player=1,online=false,replay=false,paused=false,flag=0,flagOwned=false,cars={}}
 local e={g={enabled=true,language='fr'},run={penaltyDisqualify=5,mandatoryStops=1,maxStintMin=0,minPitTime=0},guard='ready',
  profile='C',session=0,sessionType=3,time=0,lights={value=0,reason='',slowSlot=0},panel={decided='none',kind='none',title='',short=''},
  incidents={neutral=false,neutralMode='local',safetyPhase='none',greenUntil=-math.huge,standing='none',drsReason='',messageId=0,messageKind='',cars={}},
  delta={value=nil,kind=''},deltaBeep={beepId=0},penalties={requestId=0,reason='',kind='slow',giveBack=0,ai={count={},dq={}}},drs={beepId=0},
  commands={},states={},flash={eventId=0,heard=0},pits={state='pending',position=0,open=0.3,close=0.7,cars={}},race={},weather={wet=false},
  hud={aiSerial=0,aiCode='',aiTitle='',aiShort=''},sanctions={cars={}},strategy={cars={}}}
 for i=1,count do frame.cars[i]={valid=true,pit=false,safetyCar=false,penaltyType=0}; e.incidents.cars[i]={}; e.commands[i]={}; e.states[i]={}; e.pits.cars[i]={lastStop=0,stops=0}; e.sanctions.cars[i]={}; e.strategy.cars[i]={} end
 return e,frame
end
local function alongside(now) return (now>40 and now<44) or (now>60 and now<64) or (now>80 and now<84) end
local function race(withBridge,seconds,draw,flipTrack)
 setup(withBridge)
 H.flipTrack=flipTrack==true
 H.cost={update=0,updateKb=0,n=0,main=0,mainKb=0,hud=0,hudKb=0,draws=0}
 local count=6
 H.sim.carsCount=count; H.sim.isPaused=false
 local speeds={40,40.3,39.6,39.2,38.8,40.6}
 local dist={}
 for i=0,count-1 do dist[i]=(count-i)*45 end -- la voiture 0 (joueur) en tête de file au départ
 local fuel=30
 local e,frame=engine(count)
 local port=withBridge and aaiPort(bridgeSource).bridgeOpen(Layout) or nil
 local b=Bridge.new('Beta 1.46')
 -- Script réel de SpotterEngineer.
 assert(load(APP_SOURCE,'@SpotterEngineer.lua'))()
 local dt=H.raceDt or 1/30
 local lastLap={}
 local pit={state='out'} -- arrêt de la voiture 3 vers 1,95 tour : voie à 60 km/h, 6 s immobile
 for step=1,math.floor(seconds/dt) do
  H.clock=H.clock+dt
  local now=H.clock
  -- Neutralisation (SC) de 120 s à 170 s, rentrée au tour à 150 s.
  e.time=now
  e.incidents.neutral=now>=120 and now<170; e.incidents.neutralMode=e.incidents.neutral and 'sc' or 'local'
  e.incidents.safetyPhase=now>=150 and now<170 and 'in' or e.incidents.neutral and 'out' or 'none'
  if now>=170 and now<171 then e.incidents.greenUntil=now+5 end
  e.pits.state=now>=200 and 'open' or 'pending'
  for i=0,count-1 do
   local v=speeds[i+1]*(e.incidents.neutral and 0.6 or 1)
   if i==3 then
    local pr=dist[3]/L
    if pit.state=='out' and pr>=1.95 and pr<1.96 then pit.state='lane' end
    if pit.state=='lane' then v=16.67; if pr>=2.0 then pit.state='box'; pit.boxUntil=now+6 end end
    if pit.state=='box' then v=0; if now>=pit.boxUntil then pit.state='lane2' end end
    if pit.state=='lane2' then v=16.67; if pr>=2.05 then pit.state='done' end end
   end
   dist[i]=dist[i]+v*dt
   -- La voiture 1 passe à côté du joueur (à gauche) entre 40 et 44 s.
   local lateral=(i==1 and alongside(now)) and 2.6 or 0
   if i==1 and alongside(now) then dist[1]=dist[0] end
   local progress=dist[i]/L
   local c=car(i,progress,v,lateral)
   local lap=math.floor(progress)
   if lastLap[i] and lap>lastLap[i] then c.previousLapTimeMs=L/speeds[i+1]*1000 end
   if lastLap[i] and lap==lastLap[i] and H.cars[i] then c.previousLapTimeMs=H.cars[i].previousLapTimeMs end
   lastLap[i]=lap
   if i==3 then c.isInPitlane=pit.state=='lane' or pit.state=='box' or pit.state=='lane2'; c.isInPit=pit.state=='box' end
   H.cars[i]=c
  end
  -- Positions au classement.
  local order={}; for i=0,count-1 do order[#order+1]=i end
  table.sort(order,function(a,b2) return dist[a]>dist[b2] end)
  for k,i in ipairs(order) do H.cars[i].racePosition=k end
  -- Joueur : carburant, pneus, freins.
  fuel=fuel-2.5*speeds[1]*dt/L*(e.incidents.neutral and 0.6 or 1)
  local me=H.cars[0]; me.fuel=fuel
  local vkm=dist[0]/L*0.4
  for k=0,3 do me.wheels[k]={tyreCoreTemperature=82,tyreInsideTemperature=85,tyreMiddleTemperature=83,tyreOutsideTemperature=80,
   tyreOptimumTemperature=80,tyrePressure=27,tyreWear=0.08,tyreVirtualKM=vkm,tyreGrain=0,tyreBlister=0,tyreFlatSpot=0,isBlown=false,tyreDirty=0,discTemperature=450,brakeTemperature=0} end
  frame.player=1
  -- Point d'accroche des tests : état d'AdvancedIA modifié à cet instant (annonces, voitures de son image, etc.).
  if H.onStep then H.onStep(now,e,frame) end
  if port then Bridge.beat(b,port.hello); Bridge.publish(b,port.data,e,frame) end
  -- Mesure (tools : coût par image) : temps et mémoire allouée par l'app seule.
  local t0,m0=os.clock(),collectgarbage('count')
  script.update(dt)
  H.cost.update=H.cost.update+os.clock()-t0; H.cost.updateKb=H.cost.updateKb+math.max(0,collectgarbage('count')-m0); H.cost.n=H.cost.n+1
  local eng=H.audio['engine:0']; if eng and eng<H.minEngine then H.minEngine=eng end
  if draw and step%3==0 then
   local t1,m1=os.clock(),collectgarbage('count')
   H.space=vec2(860,640); script.SPE__MAIN(); check(H.fonts==0 and H.clips==0,'settings window left fonts/clips open')
   local t2,m2=os.clock(),collectgarbage('count')
   script.SPE__HUD(); check(H.fonts==0 and H.clips==0,'overlays left fonts/clips open')
   H.cost.main=H.cost.main+t2-t1; H.cost.mainKb=H.cost.mainKb+math.max(0,m2-m1); H.cost.hud=H.cost.hud+os.clock()-t2; H.cost.hudKb=H.cost.hudKb+math.max(0,collectgarbage('count')-m2); H.cost.draws=H.cost.draws+1
  end
 end
end
local function played(name) for _,p in ipairs(H.played) do if p:find(name,1,true) then return true end end return false end
local function texted(pattern) for _,t in ipairs(H.texts) do if t:find(pattern) then return true end end return false end
function T.full_race_with_bridge()
 race(true,260,true)
 check(#H.logs==0,'errors: '..table.concat(H.logs,' | '))
 check(played('FR/07_SC.wav'),'SC called by voice')
 check(played('FR/26_sc_rentre_ce_tour.wav'),'SC in this lap')
 check(played('FR/01_vert.wav'),'green')
 -- Fenêtre ouverte : clip commun, dit par le spotter (voix féminine, F/).
 check(played('FR/F/27_pit_window_open.wav'),'pit window open (spotter, female voice)')
 check(texted('Connecté à AdvancedIA') or texted('CONNECTÉ À ADVANCEDIA'),'link chip drawn')
 check(texted('FENÊTRE') and texted('^T%d+') or texted('Aucun arrêt'),'strategy window drawn')
 check(texted('GAUCHE'),'spotter overlay sides')
 check((H.images or 0)>0,'logo drawn in the header')
 check(texted('SPOTTER') and texted('ENGINEER'),'brand name in the header')
end
-- Arrivée (en jeu le 10/11/2026) : AdvancedIA suspend le pont dès la ligne (garde « finished ») et publie son résultat
-- 0,4 s plus tard ; le damier et la place sont dits à la ligne, le bilan quelques secondes après, sans attendre la
-- reconnexion du pont (au retour au stand) ; rien d'autre de l'ingénieur sur la ligne.
function T.debrief_at_the_line_while_suspended()
 local lineAt=205
 local doneAt,debriefAt,reconnect
 H.onStep=function(now,e)
  if now>=lineAt then
   H.cars[0].isRaceFinished=true; H.sim.isSessionFinished=true; e.guard='finished'
   if now>=lineAt+0.4 then e.hud.finished=true; e.hud.final=3; e.hud.grid=1 end
  end
  if not doneAt and played('143_damier_course_terminee') then doneAt=now end
  if not debriefAt and (played('147_places_perdues') or played('148_place_perdue')) then debriefAt=now end
 end
 race(true,lineAt+15,false)
 H.onStep=nil; H.sim.isSessionFinished=false
 check(#H.logs==0,'errors: '..table.concat(H.logs,' | '))
 check(doneAt and doneAt-lineAt<4,'chequered said at the line: '..tostring(doneAt and doneAt-lineAt))
 check(debriefAt and debriefAt-lineAt<12,'debrief said a few seconds after the line: '..tostring(debriefAt and debriefAt-lineAt))
 local n=0; for _,x in ipairs(H.played) do if x:find('143_damier',1,true) then n=n+1 end end
 check(n==1,'chequered once: '..n)
end
-- Voiture de sécurité d'AdvancedIA (voiture 5, signalée par son pont) classée en tête par AC (course du 3 décembre
-- 2026 : « P23 sur 22 ») : places de l'app refaites sans elle à chaque image (src/position.lua), elle n'en a plus.
function T.safety_car_ranked_ahead_not_counted()
 local raw={}
 H.onStep=function(_,_,frame)
  frame.cars[6].safetyCar=true
  local r=H.cars[5].racePosition
  for i=0,4 do local p=H.cars[i].racePosition; if p<r then H.cars[i].racePosition=p+1 end end
  H.cars[5].racePosition=1
  for i=0,5 do raw[i]=H.cars[i].racePosition end
 end
 race(true,60,false)
 H.onStep=nil
 check(#H.logs==0,'errors: '..table.concat(H.logs,' | '))
 local F=SPE_TEST.app.F
 check(F.cars[5].sc==true and F.cars[5].position==0,'safety car has no place: '..tostring(F.cars[5].position))
 for i=0,4 do check(F.cars[i].position==raw[i]-1,'car '..i..' one place up: '..F.cars[i].position..' (AC '..raw[i]..')') end
end
-- Plan d'arrêt publié pour AdvancedIA pendant une course (clé SpotterEngineer.pitplan, contrat v1).
function T.pitplan_published()
 race(true,200,false)
 local s=H.store['SpotterEngineer.pitplan']
 check(H.store['SpotterEnginer.pitplan']==s,'same plan also under the old name of the app')
 check(type(s)=='string' and s:match('^v=1;lap=%d+;compound=%-;state=%a+;window=%d+%-%d+;boxcalls=[01];stamp=%d+$') and #s<=160,'pitplan written: '..tostring(s))
 -- Duel de stratégie (1.3.4, clé SpotterEngineer.strategy, contrat v1) : écrit par l'app pendant la course.
 local u=H.store['SpotterEngineer.strategy']
 check(type(u)=='string' and u:match('^v=1;mode=%a+;rival=%-?%d+;gain=%-?%d+%.%d;lap=%d+;stamp=%d+$') and #u<=160,'strategy written: '..tostring(u))
end
function T.pit_loss_learnt_from_ai_stop()
 race(true,260,false)
 local app=SPE_TEST.app
 local loss=app.engineer.strategist.data.laneLoss
 -- Voie de 400 m à 60 km/h (24 s) contre 10,2 s en piste : environ 13,8 s de perte de voie (hors arrêt immobile).
 check(loss and loss>10 and loss<18,'lane loss learnt from the AI stop: '..tostring(loss))
 check(app.spotter.autoFlip==false,'sides agree with the CSP track position')
end
function T.sides_swapped_automatically_when_track_disagrees()
 race(true,100,false,true)
 check(SPE_TEST.app.spotter.autoFlip==true,'auto flip after repeated disagreement')
end
function T.language_switch_and_settings_saved()
 race(true,20,false)
 SPE_TEST.app.set('language','EN')
 H.texts={}
 for _=1,40 do H.clock=H.clock+1/30; script.update(1/30) end
 H.space=vec2(860,640); script.SPE__MAIN()
 check(texted('CONNECTED TO ADVANCEDIA'),'english chip')
 local saved=H.storage['spe:'] and H.storage['spe:'].settings or ''
 check(saved:find('EN',1,true),'settings saved: '..saved:sub(1,80))
end
-- Code réellement installé dans AdvancedIA (src/applier.lua) : se connecte-t-il à SpotterEngineer ?
function T.installed_aai_bridge_connects()
 check(INSTALLED_BRIDGE~='','no bridgeOpen in the installed AdvancedIA')
 bridgeSource=INSTALLED_BRIDGE
 local ok,err=pcall(race,true,130,false)
 bridgeSource=nil
 if not ok then error(err,0) end
 local app=SPE_TEST.app
 check(app.link.state=='connected','installed bridge -> '..tostring(app.link.state))
 check(app.link.remoteRelease=='Beta 1.46','release read through the bridge: '..tostring(app.link.remoteRelease))
 check(played('FR/07_SC.wav'),'SC called through the installed bridge')
end
function T.car_sound_lowered_during_radio_then_restored()
 race(true,130,false)
 local level=require('src/config').defaults().duckLevel
 check(H.minEngine<1 and H.minEngine<=level+1e-6,'engine lowered to the setting while the radio speaks: '..tostring(H.minEngine))
 -- Radio silencieuse : retour au niveau d'origine.
 SPE_TEST.app.voice.queue={}
 for _=1,300 do H.clock=H.clock+1/30; script.update(1/30); if not SPE_TEST.app.voice.current then break end end
 for _=1,60 do H.clock=H.clock+1/30; script.update(1/30) end
 check(H.audio['engine:0']==1,'engine restored: '..tostring(H.audio['engine:0']))
end
function T.overlay_settings_apply()
 race(true,40,false)
 local app=SPE_TEST.app
 H.windows=0; H.windowIds={}; script.SPE__HUD()
 check(H.windowIds['SpotterEngineer_d1_spotter'] and H.windowIds['SpotterEngineer_d1_engineer'] and H.windowIds['SpotterEngineer_d1_strategy'],'three overlays shown')
 app.set('engineerShow',false); app.set('overlaysOn',true); H.windowIds={}; script.SPE__HUD()
 check(not H.windowIds['SpotterEngineer_d1_engineer'],'engineer overlay hidden by its setting')
 app.set('overlaysOn',false); H.windowIds={}; script.SPE__HUD()
 check(next(H.windowIds)==nil,'all overlays hidden (Ctrl+Alt+J)')
 app.set('overlaysOn',true); app.backgrounds('transparent')
 check(app.cfg.spotterBackground=='transparent' and app.cfg.strategyAccent==false,'transparent backgrounds without decorative band')
 app.set('spotterHeader',false); app.set('spotterContent',0.5); app.set('spotterScale',1.4)
 H.windowIds={}; script.SPE__HUD(); check(H.fonts==0,'fonts balanced with header off and content alpha')
 app.recenter('spotter'); check(app.cfg.spotterX==-1 and app.cfg.spotterScale==0.85,'recenter (size of a new install, 0.85)')
 app.lockAll(false); check(not app.allLocked(),'unlock all'); app.lockAll(true); check(app.allLocked(),'lock all')
end
-- Chaque onglet et chaque section de la fenêtre de réglages, en français puis en anglais, à la taille d'origine
-- (860 × 640) et dans une fenêtre très haute (tout le contenu dessiné).
function T.every_settings_page_draws()
 race(true,60,false)
 local app=SPE_TEST.app
 local Config=require('src/config')
 H.space=vec2(860,640); script.SPE__MAIN()
 -- Une erreur de dessin rattrapée par la protection de la fenêtre (app.errors) doit faire échouer le test.
 local errorsBefore=app.errors.count
 -- Beta 2.3.0 : aussi en italien et en espagnol, Beta 2.3.2 en allemand (packs du dépôt des langues, quand il est là).
 local langs={'FR','EN'}
 for code,text in pairs(PACK_TEXTS or {}) do
  local pack=assert(require('src/langpack').parse(text))
  require('src/lang').install(code,pack); require('src/catalog').install(code,pack); langs[#langs+1]=code
 end
 for _,lang in ipairs(langs) do
  app.set('language',lang)
  for _,tab in ipairs(Config.tabs) do
   local list=Config.sectionsOf[tab] or {false}
   for _,sec in ipairs(list) do
    app.view.tab=tab; if sec then app.view.section[tab]=sec.id end
    for _,size in ipairs({vec2(860,640),vec2(860,4200)}) do
     H.texts={}; H.logs={}; H.space=size; script.SPE__MAIN()
     local name=tab..(sec and ('/'..sec.id) or '')..' ('..lang..', '..size.y..')'
     check(#H.logs==0,name..': '..table.concat(H.logs,' | '))
     check(H.fonts==0 and H.clips==0,name..' left fonts or clips open')
     check(#H.texts>15,name..' drew its content: '..#H.texts)
     for _,t in ipairs(H.texts) do check(utf8.len(t),name..': broken UTF-8 in « '..t:gsub('[\128-\255]','?')..' »') end
     check(app.errors.count==errorsBefore,name..': draw error caught: '..tostring(app.errors.last))
    end
   end
  end
 end
 -- Largeur minimale (760 px), radio coupée : l'en-tête reste dessiné sans erreur.
 app.set('language','FR'); app.toggleMute(); app.view.tab='spotter'
 H.texts={}; H.space=vec2(760,640); script.SPE__MAIN()
 check(app.errors.count==errorsBefore and H.fonts==0 and H.clips==0,'narrow window with radio muted')
 app.toggleMute(); app.set('language','EN')
 -- Réinitialiser une section, puis tout (deux clics) : valeurs par défaut, langue gardée.
 app.set('gapEvery',4); app.set('spotterScale',1.6)
 app.resetAll()
 check(app.cfg.gapEvery==2 and app.cfg.spotterScale==0.85 and app.cfg.language=='EN','reset all keeps the language')
 app.toggleMute(); check(app.radioMuted==true and app.voice.muted==true,'radio muted'); app.toggleMute(); check(not app.voice.muted,'radio back')
end
-- Beta 2.3.2 (méthode responsive commune v4, triple écran) : overlays par défaut sur le tiers central d'un écran plus
-- large que 2,5 fois sa hauteur, toute la largeur d'un écran simple (même ultra-large) ; position enregistrée gardée ;
-- taille par défaut jamais calculée d'après l'écran.
function T.overlays_triple_screen_default_place()
 race(true,10,false)
 local app=SPE_TEST.app
 local Overlays=require('src/overlays')
 local function pos(id)
  local p
  local real=ui.transparentWindow
  ui.transparentWindow=function(wid,ps,size,a,b,content) if wid:find(id,1,true) then p={x=ps.x,y=ps.y,w=size.x} end return real(wid,ps,size,a,b,content) end
  script.SPE__HUD(); ui.transparentWindow=real
  return p
 end
 for _,case in ipairs({{1920,1080,false},{2560,1080,false},{3440,1440,false},{5760,1080,true},{7680,1440,true}}) do
  H.screenSize=vec2(case[1],case[2])
  local name=case[1]..'x'..case[2]
  local zx,zw=Overlays.zone(case[1],case[2])
  check((zx>0)==case[3] and (not case[3] or zx==case[1]/3 and zw==case[1]/3),name..': zone '..zx..','..zw)
  local sp,st=pos('spotter'),pos('strategy')
  check(sp and st,name..': overlays drawn')
  if sp and st then
   check(sp.x==math.floor(zx+zw*0.015+0.5) and sp.x==math.floor(sp.x),name..': spotter at '..sp.x)
   check(st.x+st.w<=zx+zw and st.x>=zx+zw/2,name..': strategy on the right of the zone, '..st.x)
   check(math.abs(sp.w-Overlays.design.spotter*0.85)<1e-9,name..': default size (0.85) not from the screen ('..sp.w..')')
  end
 end
 -- Position enregistrée par le joueur : jamais déplacée par le triple écran.
 app.set('spotterX',300); app.set('spotterY',200)
 local sp=pos('spotter'); check(sp and sp.x==300 and sp.y==200,'saved position kept on a triple screen')
 app.set('spotterX',-1); app.set('spotterY',-1)
 H.screenSize=nil
end
-- Déverrouillé : glisser déplace, le coin agrandit, le clic droit verrouille (souris simulée).
function T.overlay_drag_resize_and_lock()
 race(true,30,false)
 local app=SPE_TEST.app
 -- Taille 1 posée (défaut 0,85 depuis la méthode v5) : les valeurs attendues ci-dessous partent de 1.
 app.set('spotterScale',1)
 app.set('spotterLocked',false)
 H.activeId='##spe_mv1_spotter'; H.delta=vec2(10,5); script.SPE__HUD()
 check(app.cfg.spotterX==math.floor(1920*0.015+10+0.5) and app.cfg.spotterY==math.floor(1080*0.26+5+0.5),'dragged: '..app.cfg.spotterX..','..app.cfg.spotterY)
 -- Glissé lent (1 px par image pendant 60 images) : il avance de 60 px (les fractions s'additionnent).
 local x0=app.cfg.spotterX
 H.delta=vec2(1,0); for _=1,60 do script.SPE__HUD() end
 check(app.cfg.spotterX==x0+60,'slow drag moves: '..app.cfg.spotterX-x0)
 H.activeId=nil; script.SPE__HUD()
 -- Agrandissement lent (2 px par image) : la taille grandit à chaque image au lieu de rester figée.
 H.activeId='##spe_rs_spotter'; H.delta=vec2(2,0); for _=1,30 do script.SPE__HUD() end
 check(app.cfg.spotterScale>1.15 and app.cfg.spotterScale<1.25,'slow resize grows: '..app.cfg.spotterScale)
 H.activeId=nil; script.SPE__HUD(); app.set('spotterScale',1)
 H.activeId='##spe_mv1_spotter'; H.delta=vec2(10,5)
 H.activeId='##spe_rs_spotter'; H.delta=vec2(34,0); script.SPE__HUD()
 check(math.abs(app.cfg.spotterScale-1.1)<0.03,'resized: '..app.cfg.spotterScale)
 H.activeId=nil; H.delta=nil; H.hoverId='##spe_mv1_spotter'; H.rightClick=true; script.SPE__HUD()
 check(app.cfg.spotterLocked==true,'right-click locks')
 H.hoverId=nil; H.rightClick=false
end
-- Bureaux d'applications AC : chacun garde ses overlays ; un bureau jamais réglé est vide ; tout est enregistré.
function T.overlays_are_per_desktop()
 race(true,30,false)
 local app=SPE_TEST.app
 -- Bureau 1 (configuration existante gardée) : spotter déplacé.
 app.set('spotterX',100); app.set('spotterY',200)
 H.windowIds={}; script.SPE__HUD()
 check(H.windowIds['SpotterEngineer_d1_spotter'] and H.windowIds['SpotterEngineer_d1_strategy'],'desktop 1 shows its overlays')
 -- Bureau 2 jamais réglé : vide.
 H.desktop=1; H.windowIds={}; script.SPE__HUD()
 check(app.desktop==2 and next(H.windowIds)==nil,'desktop 2 starts empty')
 check(app.cfg.spotterX==-1,'desktop 2 has its own positions')
 -- On y affiche seulement la stratégie, ailleurs.
 app.set('strategyShow',true); app.set('strategyX',50)
 H.windowIds={}; script.SPE__HUD()
 check(H.windowIds['SpotterEngineer_d2_strategy'] and not H.windowIds['SpotterEngineer_d2_spotter'],'desktop 2: strategy only')
 -- Retour au bureau 1 : ses réglages reviennent intacts.
 H.desktop=0; H.windowIds={}; script.SPE__HUD()
 check(app.cfg.spotterX==100 and app.cfg.spotterY==200 and app.cfg.strategyX==-1 and app.cfg.engineerShow==true,'desktop 1 restored')
 local counts=app.desktopCounts()
 check(counts[1]==3 and counts[2]==1 and counts[3]==-1,'counts per desktop: '..tostring(counts[1])..','..tostring(counts[2])..','..tostring(counts[3]))
 -- Enregistré : les deux bureaux sont dans les réglages sauvegardés.
 for _=1,60 do H.clock=H.clock+1/30; script.update(1/30) end
 local saved=JSON.parse(H.storage['spe:'].settings)
 check(saved.desktops and saved.desktops['1'].spotterX==100 and saved.desktops['2'].strategyShow==true and saved.desktops['2'].spotterShow==false,'desktops saved')
 -- Copier ce bureau vers les autres.
 app.copyDesktopToAll(); counts=app.desktopCounts()
 check(counts[2]==3 and counts[4]==3,'copied to all desktops')
 -- Vider ce bureau.
 app.clearDesktop(); check(app.cfg.spotterShow==false and app.desktopCounts()[1]==0,'desktop cleared')
end
-- Relancement avec des bureaux déjà enregistrés : chaque bureau retrouve les siens, même si le dernier bureau actif
-- était un autre ; un bureau jamais réglé reste vide ; un bureau illisible garde le bureau actif.
function T.desktops_survive_a_restart()
 race(true,10,false)
 local app=SPE_TEST.app
 app.set('spotterX',111); app.set('engineerShow',false)
 H.desktop=1; script.SPE__HUD()
 app.set('strategyShow',true); app.set('strategyX',222)
 for _=1,60 do H.clock=H.clock+1/30; script.update(1/30) end
 -- Dernier enregistrement fait sur le bureau 2 : les réglages principaux contiennent ceux du bureau 2.
 H.keepStorage=true; H.startDesktop=0
 race(true,1,false)
 H.keepStorage=nil; H.startDesktop=nil
 app=SPE_TEST.app
 check(app.desktop==1 and app.cfg.spotterX==111 and app.cfg.engineerShow==false and app.cfg.strategyX==-1,'desktop 1 restored after restart: '..app.cfg.spotterX..','..app.cfg.strategyX)
 local counts=app.desktopCounts()
 check(counts[1]==2 and counts[2]==1 and counts[3]==-1,'counts after restart: '..counts[1]..','..counts[2]..','..counts[3])
 H.desktop=2; script.SPE__HUD()
 check(app.desktop==3 and app.cfg.spotterShow==false and app.cfg.engineerShow==false and app.cfg.strategyShow==false,'desktop 3 empty after restart')
 H.desktop=1; script.SPE__HUD()
 check(app.cfg.strategyX==222 and app.cfg.spotterShow==false,'desktop 2 restored after restart')
 -- Bureau illisible un instant : on reste sur le bureau 2.
 H.desktop=-5; script.SPE__HUD()
 check(app.desktop==2 and app.desktopAvailable==false and app.cfg.strategyX==222,'unreadable desktop keeps the active one')
 H.desktop=0
end
-- Fenêtre de réglages en jeu (Beta 2.0.0, comme SuperHUD) : fenêtre CSP factice (ac.getAppWindows / ac.accessAppWindow).
local function fakeWindows()
 local w={open=true,pos=vec2(100,80),sz=vec2(860,640)}
 local o={}
 function o:valid() return true end
 function o:visible() return w.open end
 function o:setVisible(v) w.open=v; return self end
 function o:position() return w.pos end
 function o:size() return w.sz end
 function o:move(p) w.pos=p; return self end
 function o:resize(s) w.sz=s; return self end
 ac.getAppWindows=function() return {{name='IMGUI_LUA_SpotterEngineer_game',title='SpotterEngineer - Config'}} end
 ac.accessAppWindow=function(name) if name=='IMGUI_LUA_SpotterEngineer_game' then return o end return nil end
 return w
end
local function noWindows() ac.getAppWindows=nil; ac.accessAppWindow=nil; require('src/port').forgetGameWindow() end
-- Fenêtre dessinée sur un nouveau bureau avant update() : le réglage fait aussitôt va dans ce bureau.
function T.game_window_edits_the_desktop_it_is_on()
 race(true,10,false)
 local app=SPE_TEST.app
 app.set('spotterX',100)
 H.desktop=1; H.space=vec2(860,640); script.SPE__GAME()
 check(app.desktop==2,'game window reads the desktop before drawing: '..tostring(app.desktop))
 app.set('spotterX',300)
 H.desktop=0; script.SPE__GAME()
 check(app.desktop==1 and app.cfg.spotterX==100,'desktop 1 untouched: '..app.cfg.spotterX)
 H.desktop=1; script.SPE__MAIN()
 check(app.desktop==2 and app.cfg.spotterX==300,'desktop 2 kept its change (pits window reads the desktop too)')
 H.desktop=0
end
-- Ouverte ou fermée, place et taille : propres à chaque bureau, enregistrées.
function T.game_window_state_per_desktop()
 local w=fakeWindows()
 race(true,10,false)
 H.space=vec2(860,640); script.SPE__GAME()
 H.desktop=1; H.clock=H.clock+1/30; script.update(1/30)
 check(w.open==false,'desktop 2 never seen: settings window closed')
 w.open=true; w.pos=vec2(500,300); script.SPE__GAME()
 H.desktop=0; H.clock=H.clock+1/30; script.update(1/30)
 check(w.open==true and w.pos.x==100 and w.pos.y==80,'desktop 1: open, its place back: '..w.pos.x..','..w.pos.y)
 w.open=false; H.clock=H.clock+1/30; script.update(1/30)
 H.desktop=1; H.clock=H.clock+1/30; script.update(1/30)
 check(w.open==true and w.pos.x==500 and w.pos.y==300,'desktop 2: open, its place: '..w.pos.x)
 H.desktop=0; H.clock=H.clock+1/30; script.update(1/30)
 check(w.open==false,'desktop 1: closed as it was left')
 for _=1,60 do H.clock=H.clock+1/30; script.update(1/30) end
 local saved=JSON.parse(H.storage['spe:'].settings)
 local g=saved.gameWindows
 check(g and g['2'] and g['2'].x==500 and g['2'].open==true and g['1'].open==false and g['1'].x==100,'saved per desktop')
 noWindows(); H.desktop=0
end
-- Croix de la fenêtre de réglages en jeu (comme SuperHUD) : ferme cette fenêtre seulement, jamais la fenêtre des stands.
function T.game_window_close_cross()
 local w=fakeWindows()
 race(true,10,false)
 local app=SPE_TEST.app
 H.space=vec2(860,640)
 H.clickId='##spe_close_window'; script.SPE__MAIN(); H.clickId=nil
 check(w.open==true,'pits window: no cross')
 H.clickId='##spe_close_window'; script.SPE__GAME(); H.clickId=nil
 check(w.open==false,'game window: the cross closes it')
 check(app.cfg.enabled==true,'the app stays on (overlays stay)')
 H.clock=H.clock+1/30; script.update(1/30)
 for _=1,60 do H.clock=H.clock+1/30; script.update(1/30) end
 local g=JSON.parse(H.storage['spe:'].settings).gameWindows
 check(g and g['1'] and g['1'].open==false,'closed on this desktop, saved')
 noWindows()
end
-- Caméra sur une autre voiture (Beta 2.0.0) : la radio reste celle du joueur, annonce pour annonce.
function T.radio_unchanged_when_watching_another_car()
 local function spoken()
  math.randomseed(7); race(true,260,false)
  local out={}
  for _,e in ipairs(SPE_TEST.app.voice.log) do if e.spoken then out[#out+1]=e.key..'|'..tostring(e.text) end end
  return out,SPE_TEST.app
 end
 local own=spoken()
 H.sim.focusedCar=2
 local other,app=spoken()
 H.sim.focusedCar=nil
 check(app.F.focus==2 and not require('src/focus').subject(app.focus,app.F).own,'camera followed car 2')
 check(#own>5 and #own==#other,'same number of spoken calls: '..#own..' / '..#other)
 local same=true
 for k=1,math.max(#own,#other) do if own[k]~=other[k] then same=false; check(false,'call '..k..' differs: '..tostring(own[k])..' / '..tostring(other[k])); break end end
 check(same,'same radio, call for call')
end
-- Stratégie d'une IA (Beta 2.3.2, demande du pilote du 15/12/2026 : « 0 arrêt prévu » en course F1 avec un arrêt
-- obligatoire) : clé ACAdvancedIA.Bridge.Plan.v1 lue pour la voiture regardée ; prochain arrêt (obligatoire compris),
-- fenêtre, gommes, usure. Sans la clé : jamais « 0 prévu » quand une règle impose un arrêt.
function T.ai_strategy_from_the_plan_key()
 race(true,30,false)
 local app=SPE_TEST.app
 app.set('strategyShow',true)
 local Overlays=require('src/overlays')
 local function hud() H.clock=H.clock+1/30; script.update(1/30); H.texts={}; H.windowIds={}; script.SPE__HUD() end
 H.sim.focusedCar=2
 local plan=require('src/port').planOpen()
 local ok,err=pcall(function()
 plan.planVersion=1; plan.mandatoryStops=1; plan.totalLaps=20
 local pc=plan.cars[2]
 pc.valid=true; pc.windowStops=0; pc.mandatoryOwed=1; pc.mandatoryLap=9; pc.windowFromLap=5; pc.windowToLap=17
 pc.stopLap=9; pc.totalStops=1; pc.compound='C4'; pc.nextCompound='C3'
 pc.wear=34; pc.wearRate=3.4; pc.wearLimit=60; pc.risk=47; pc.stintLaps=9
 hud()
 check(texted('PROCHAIN') and texted('^T9$') and texted('OBLIGATOIRE'),'next stop: lap 9, the mandatory one')
 check(texted('1 dû · T9'),'mandatory stop due, its lap')
 check(texted('C4 → C3') and texted('USURE') and texted('34 %% · 3,4 %%/tour') and texted('arrêt à 60 %%'),'tyres, wear and threshold')
 check(texted('RISQUE') and texted('47 %%'),'risk')
 check(texted('1 fait%(s%) · 0 prévu') or texted('0 fait%(s%) · 1 prévu'),'stops made and to come')
 check(Overlays.otherMismatch==0,'AI strategy panel height matches its content: '..tostring(Overlays.otherMismatch))
 pc.mandatoryOwed=0; pc.stopLap=-1; pc.totalStops=1; hud()
 check(texted('fait') and texted('Aucun arrêt prévu'),'mandatory stop done, no more stop')
 check(Overlays.otherMismatch==0,'height after the stop: '..tostring(Overlays.otherMismatch))
 app.link.cars[2].called=true; app.link.cars[2].lastReason=5; pc.wear=-1; hud()
 check(Overlays.otherMismatch==0,'height with the call banner, a penalty and no wear: '..tostring(Overlays.otherMismatch))
 app.link.cars[2].called=false; app.link.cars[2].lastReason=0
 -- AdvancedIA sans la clé (planVersion 0) : volet du pont seul, jamais « 0 prévu » sous une règle d'arrêt.
 plan.planVersion=0; app.link.d.mandatoryStops=1; app.link.cars[2].plannedStops=0; hud()
 check(not texted('USURE') and texted('PLAN ADVANCEDIA'),'no plan key: bridge panel')
 check(not texted('0 prévu'),'no plan key, mandatory rule: never 0 planned')
 end)
 -- Toujours défait (un échec ne laisse ni la caméra ni la clé aux tests suivants).
 H.sim.focusedCar=nil; plan.planVersion=0
 if not ok then error(err,0) end
end
-- Overlays Ingénieur et Stratégie de la voiture suivie par la caméra (Beta 2.0.0, comme SuperHUD) : nom et étiquette
-- CAMÉRA, données partielles sans physique, plan publié par AdvancedIA pour elle ; réglage propre au bureau.
function T.overlays_follow_the_camera_car()
 race(true,30,false)
 local app=SPE_TEST.app
 app.set('strategyShow',true)
 local function hud() H.texts={}; H.windowIds={}; script.SPE__HUD() end
 hud()
 check(texted('MOY%. 3 T') and texted('MEILLEUR'),'own car: pace with the 3-lap average and the best lap')
 check(not texted('CAMÉRA'),'own car: no camera tag')
 H.sim.focusedCar=2
 H.clock=H.clock+1/30; script.update(1/30); hud()
 check(texted('PILOTE 3') and texted('CAMÉRA'),'watched car: its name and the camera tag')
 check(texted('Données partielles'),'watched car without physics: partial data, never 0 L')
 check(texted('PLAN ADVANCEDIA'),'watched car: the plan AdvancedIA publishes for it')
 check(not texted('COÛT SELON LE TOUR'),'watched car: never the player\'s cost chart')
 -- Pont v2 : dernière sanction, puis abandon (champs lus tels que publiés par AdvancedIA).
 -- Hauteur du volet calculée avant le dessin : jamais celle de l'image d'avant (bandeau d'appel, sanction, panne).
 local Overlays=require('src/overlays')
 check(Overlays.otherMismatch==0,'watched car panel height matches its content: '..tostring(Overlays.otherMismatch))
 local lc=app.link.cars[2]
 lc.called=true; lc.failure=1; hud()
 check(Overlays.otherMismatch==0,'height with the call banner and a failure: '..tostring(Overlays.otherMismatch))
 lc.called=false; lc.failure=0
 lc.lastReason=5; hud()
 check(Overlays.otherMismatch==0,'height with a penalty line: '..tostring(Overlays.otherMismatch))
 check(texted('SANCTION') and texted('contact'),'watched car: its last penalty and reason')
 lc.lastReason=42; hud(); check(texted('autre'),'unknown reason code: other')
 lc.retired=true; hud()
 check(texted('ABANDON') and not texted('PROCHAIN'),'retired AI: RETIRED only')
 lc.retired=false; lc.lastReason=0
 -- Réglage propre au bureau : coupé sur le bureau 2, gardé sur le bureau 1.
 H.desktop=1; H.clock=H.clock+1/30; script.update(1/30); app.set('strategyShow',true); app.set('followCamera',false)
 H.clock=H.clock+1/30; script.update(1/30); hud()
 check(not texted('CAMÉRA'),'follow off on desktop 2: own car')
 H.desktop=0; H.clock=H.clock+1/30; script.update(1/30); hud()
 check(app.cfg.followCamera==true and texted('CAMÉRA'),'desktop 1 still follows the camera')
 H.sim.focusedCar=nil; H.desktop=0
end
-- Accueil : tous les overlays déverrouillés puis verrouillés d'un clic (comme SuperHUD).
function T.home_locks_all_overlays()
 race(true,10,false)
 local app=SPE_TEST.app
 H.space=vec2(860,640); script.SPE__MAIN(); app.view.tab='home'
 check(app.allLocked(),'locked at start')
 H.texts={}; script.SPE__MAIN()
 check(texted('DÉVERROUILLER TOUS LES OVERLAYS'),'home offers to unlock all')
 H.clickId='##spe_home_lockall'; script.SPE__MAIN(); H.clickId=nil
 check(not app.cfg.spotterLocked and not app.cfg.engineerLocked and not app.cfg.strategyLocked,'all unlocked')
 H.texts={}; script.SPE__MAIN()
 check(texted('VERROUILLER TOUS LES OVERLAYS') and not texted('DÉVERROUILLER'),'then offers to lock all')
 H.clickId='##spe_home_lockall'; script.SPE__MAIN(); H.clickId=nil
 check(app.allLocked(),'all locked again')
end
-- Radio de la voiture regardée (Beta 2.0.0, src/spectator.lua) : jamais quand le joueur pilote, même réglage allumé.
local function withSpectator(fn)
 local entry=require('src/config').index.spectatorRadio
 local old=entry[2]; entry[2]=true
 local ok,err=pcall(fn)
 entry[2]=old
 if not ok then error(err,0) end
end
function T.spectator_radio_never_while_driving()
 withSpectator(function()
  local function spoken()
   math.randomseed(7); race(true,260,false)
   local out={}
   for _,e in ipairs(SPE_TEST.app.voice.log) do if e.spoken then out[#out+1]=e.key..'|'..tostring(e.text) end end
   return out
  end
  local own=spoken()
  H.sim.focusedCar=2
  local other=spoken()
  H.sim.focusedCar=nil
  check(SPE_TEST.app.cfg.spectatorRadio==true,'setting on')
  check(#own>5 and #own==#other,'driving, camera elsewhere, setting on: same number of calls: '..#own..' / '..#other)
  for k=1,math.max(#own,#other) do if own[k]~=other[k] then check(false,'call '..k..' differs: '..tostring(own[k])..' / '..tostring(other[k])); break end end
 end)
end
-- Joueur qui abandonne, caméra sur la voiture 2 : sa radio à elle (nom et CAMÉRA), drapeaux communs compris ; rien de
-- propre au joueur (delta de la voiture de sécurité, plan d'arrêt de son ingénieur).
function T.spectator_radio_when_not_driving()
 withSpectator(function()
  H.sim.focusedCar=1
  H.onStep=function(now) if now>=5 then H.cars[0].isRetired=true end end
  race(true,200,false)
  H.onStep=nil; H.sim.focusedCar=nil
  local log=SPE_TEST.app.voice.log
  local tagged,untagged,sc,own=0,{},false,{}
  for _,e in ipairs(log) do
   if e.at and e.at>=8 and e.spoken then
    local text=tostring(e.text)
    if text:find('^Pilote 2 · CAMÉRA · ') then
     tagged=tagged+1
     if e.key=='neutral' then sc=true end
     if e.key=='delta' or e.key=='box' or e.key=='penalty' or e.key=='blue' then own[#own+1]=e.key end
    elseif tostring(e.key):sub(1,5)~='test:' then untagged[#untagged+1]=e.key..'|'..text end
   end
  end
  check(tagged>0,'the watched car speaks: '..tagged)
  local brief=false
  for _,e in ipairs(log) do if e.spoken and tostring(e.text):find('^Pilote 2 · CAMÉRA · Tu es P%d') then brief=true end end
  check(brief,'on arrival: its position and gaps at once')
  check(sc,'safety car said on its radio (a flag for everyone)')
  check(#own==0,'nothing about the player: '..table.concat(own,','))
  check(#untagged==0,'no player radio while watching: '..table.concat(untagged,' / '))
  H.texts={}; H.windowIds={}; script.SPE__HUD()
  check(not texted('^SPOTTER$') and texted('^PILOTE 2$'),'spotter overlay shows the watched car, not the player')
  local app=SPE_TEST.app; app.spotter.prox.left=true; app.spectator.s.prox.left=false; app.spectator.s.prox.right=false
  H.texts={}; H.windowIds={}; script.SPE__HUD()
  check(texted(require('src/lang').t.ov.clear),'sides of the watched car, not the player frozen ones')
 end)
end
-- Retour à la radio du joueur : sa mémoire (délais, annonces entendues) remise telle qu'avant la voiture regardée.
function T.spectator_leaves_player_memory_untouched()
 withSpectator(function()
  H.sim.focusedCar=1
  H.onStep=function(now)
   if now>=5 then H.cars[0].isRetired=true end
   local v=SPE_TEST.app and SPE_TEST.app.voice
   if v and now>=6 and now<6.05 then v.last.probe=6; v.heard.probe=6 end
   if now>=180 then H.sim.focusedCar=0 end
  end
  race(true,190,false)
  H.onStep=nil; H.sim.focusedCar=nil
  local v=SPE_TEST.app.voice
  check(v.last.probe==6 and v.heard.probe==6,'player memory kept')
  check(v.last.neutral==nil,'the watched car safety car call left no cooldown on the player radio')
 end)
end
-- Le pont de la voiture regardée garde le départ et le redémarrage d'AdvancedIA.
function T.spectator_global_fields()
 local S=require('src/spectator'); local has={}
 for _,k in ipairs(S.GLOBAL) do has[k]=true end
 check(has.standing and has.serial,'standing and serial copied for the watched car')
end
-- Défauts de pneus de l'overlay Ingénieur aux seuils de la radio (comme SuperHUD) : cloques au-delà de 0,35.
function T.overlay_tyre_defects_use_radio_thresholds()
 race(true,10,false)
 local function hud() H.clock=H.clock+1/30; script.update(1/30); H.texts={}; H.windowIds={}; script.SPE__HUD() end
 H.cars[0].wheels[0].tyreBlister=0.32; hud()
 check(not texted('CLOQUES'),'blisters 0.32: not shown (radio threshold 0.35)')
 H.cars[0].wheels[0].tyreBlister=0.4; hud()
 check(texted('CLOQUES'),'blisters 0.4: shown')
 H.cars[0].wheels[0].tyreBlister=0; H.cars[0].wheels[0].tyreGrain=0.4; hud()
 check(not texted('GRAINAGE'),'graining on tyres not yet warm for 60 s: not shown')
end
-- Accueil sans les volumes ni le son de la voiture pendant la radio (demande du pilote, 15/11/2026) : onglet Radio seul.
function T.home_without_volumes()
 race(true,10,false)
 local app=SPE_TEST.app
 H.space=vec2(860,640); script.SPE__MAIN(); app.view.tab='home'
 H.texts={}; script.SPE__MAIN()
 check(not texted('Volume général') and not texted('voiture pendant la radio'),'home: no volumes, no car sound setting')
 app.view.tab='radio'; H.texts={}; script.SPE__MAIN()
 check(texted('Volume général'),'radio tab: volumes still there')
end
-- Changement de caméra entre deux IA sous voiture de sécurité : jamais la radio du joueur entre les deux, un seul
-- « voiture de sécurité » par voiture.
function T.spectator_switch_under_safety_car()
 local entry=require('src/config').index.spectatorRadio
 local old=entry[2]; entry[2]=true
 H.sim.focusedCar=1
 H.onStep=function(now) if now>=5 then H.cars[0].isRetired=true end; if now>=130 then H.sim.focusedCar=2 end end
 race(true,160,false)
 H.onStep=nil; H.sim.focusedCar=nil; entry[2]=old
 local untagged,neutral3={},0
 for _,e in ipairs(SPE_TEST.app.voice.log) do
  if e.spoken and e.at and e.at>=8 then
   local text=tostring(e.text)
   if not text:find('· CAMÉRA ·') and tostring(e.key):sub(1,5)~='test:' then untagged[#untagged+1]=e.key..'|'..text end
   if text:find('^Pilote 3 · CAMÉRA · ') and e.key=='neutral' then neutral3=neutral3+1 end
  end
 end
 check(#untagged==0,'never the player radio between two watched cars: '..table.concat(untagged,' / '))
 check(neutral3<=1,'safety car said at most once for the new car: '..neutral3)
end
-- Relecture du 15/11/2026 : réglages illisibles jamais écrasés avant un vrai changement du pilote.
function T.unreadable_settings_not_overwritten()
 H.storage={['spe:']={settings='{ce texte est abîmé'}}; H.keepStorage=true
 race(true,5,false)
 H.keepStorage=nil
 for _=1,60 do H.clock=H.clock+1/30; script.update(1/30) end
 check(H.storage['spe:'].settings=='{ce texte est abîmé','unreadable settings kept as they were')
 SPE_TEST.app.set('language','EN')
 for _=1,60 do H.clock=H.clock+1/30; script.update(1/30) end
 check(H.storage['spe:'].settings:find('"EN"',1,true)~=nil,'saved after a real change')
end
-- Bureau jamais lisible depuis le lancement (CSP sans bureaux) : un seul bureau, le 1 ; overlays affichés.
function T.desktop_never_readable_uses_desktop_one()
 H.startDesktop=-5
 race(true,10,false)
 H.startDesktop=nil
 local app=SPE_TEST.app
 H.windowIds={}; script.SPE__HUD()
 check(app.desktop==1 and app.desktopAvailable==true and H.windowIds['SpotterEngineer_d1_spotter'],'never readable: desktop 1, overlays drawn')
 H.desktop=0
end
-- Version « Beta 2.0.0 » jamais affichée « vBeta 2.0.0 » ; fonds rétablis sans rallumer la barre d'accent.
function T.header_version_and_backgrounds()
 race(true,5,false)
 local app=SPE_TEST.app
 H.space=vec2(860,640); H.texts={}; script.SPE__MAIN()
 check(not texted('vBeta'),'no « vBeta »')
 app.backgrounds('transparent'); app.backgrounds('solid')
 check(app.cfg.spotterAccent==false and app.cfg.engineerAccent==false,'restoring backgrounds keeps the accent bar off')
end
-- Renommage (SpotterEnginer -> SpotterEngineer, 15/11/2026) : réglages de l'ancien dossier repris au premier lancement.
function T.settings_imported_from_old_name()
 -- Texte enregistré par CSP (JSON réel en jeu ; sérialiseur de l'hôte de test ici).
 local old=JSON.stringify({schema=6,language='EN',volume=1.2})
 H.stateDir='C:/state'
 H.preFiles={['C:/state/lua/app/SpotterEnginer.ini']='[STRING]'..string.char(10).."123='"..old.."'"..string.char(10)}
 race(true,5,false)
 H.stateDir=nil; H.preFiles=nil
 check(SPE_TEST.app.cfg.language=='EN' and math.abs(SPE_TEST.app.cfg.volume-1.2)<1e-6,'old settings taken over')
end
-- Ancien dossier SpotterEnginer encore installé : avertissement sur l'accueil.
function T.old_folder_warning()
 H.preFiles={[H.appsDir..'/SpotterEnginer/manifest.ini']='NAME=SpotterEnginer'}
 race(true,5,false)
 H.preFiles=nil
 local app=SPE_TEST.app
 H.space=vec2(860,640); script.SPE__MAIN(); app.view.tab='home'; H.texts={}; script.SPE__MAIN()
 check(app.oldFolder==true and texted('apps/lua/SpotterEnginer'),'old folder: warning on the home page')
end
-- « Masquer en rediffusion » : coupé, les overlays restent affichés en rediffusion (dernier état d'AdvancedIA).
function T.hide_in_replays_setting_works()
 race(true,20,false)
 local app=SPE_TEST.app
 app.link.state='suspended'; app.link.reason='replay'; app.F.replay=true
 app.cfg.hideReplay=false; H.windowIds={}; script.SPE__HUD()
 check(H.windowIds['SpotterEngineer_d1_spotter'],'replay, setting off: overlays shown')
 app.cfg.hideReplay=true; H.windowIds={}; script.SPE__HUD()
 check(not H.windowIds['SpotterEngineer_d1_spotter'],'replay, setting on: hidden')
end
-- Bureau illisible (comme SuperHUD) : overlays suspendus, leurs réglages refusés (ils iraient dans un autre bureau).
function T.unreadable_desktop_suspends_overlays()
 race(true,10,false)
 local app=SPE_TEST.app
 H.windowIds={}; script.SPE__HUD()
 check(H.windowIds['SpotterEngineer_d1_spotter'],'desktop 1 drawn')
 H.desktop=-5; H.windowIds={}; script.SPE__HUD()
 check(app.desktopAvailable==false and next(H.windowIds)==nil,'unreadable: nothing drawn')
 local x=app.cfg.spotterX; app.set('spotterX',x+50)
 check(app.cfg.spotterX==x,'unreadable: overlay setting refused')
 app.set('language','EN'); check(app.cfg.language=='EN','unreadable: other settings still change')
 H.desktop=0; H.windowIds={}; script.SPE__HUD()
 check(H.windowIds['SpotterEngineer_d1_spotter'],'readable again: drawn')
end
-- Une section coupée fait taire ses annonces sans changer les choix qu'elle contient ; elle les retrouve rallumée,
-- et après un relancement.
function T.section_off_silences_its_calls()
 race(true,10,false)
 local app=SPE_TEST.app
 app.set('raceControl',false); app.set('sec_penalties',false)
 check(app.cfg.blueFlags==true and app.run.blueFlags==false,'flags off: blue flags silenced, choice kept')
 check(app.cfg.penaltiesVoice==true and app.run.penaltiesVoice==false and app.run.trackLimits==false,'penalties off')
 check(app.run.raceControl==false and app.run.gapEvery==app.cfg.gapEvery and app.run.deltaVoice==true,'other settings read through')
 -- Les sous-réglages des sections sans interrupteur et des overlays ne sont jamais forcés.
 app.set('spotterShow',false); check(app.run.spotterLocked==app.cfg.spotterLocked,'overlay keys never forced')
 app.set('spotterShow',true)
 -- Relancement : choix et sections retrouvés.
 for _=1,60 do H.clock=H.clock+1/30; script.update(1/30) end
 H.keepStorage=true; race(true,1,false); H.keepStorage=nil
 app=SPE_TEST.app
 check(app.cfg.raceControl==false and app.cfg.blueFlags==true and app.run.blueFlags==false,'kept after restart')
 app.set('raceControl',true); app.set('sec_penalties',true)
 check(app.run.blueFlags==true and app.run.penaltiesVoice==true and app.run.trackLimits==true,'sections back on')
end
-- Course de 10 tours (pas de 0,1 s) : pas plus de 3 informations par tour en moyenne une fois la SC passée (hors côte à
-- côte et direction de course), et jamais le même texte deux fois en 150 s.
-- Demande du pilote (05/11/2026) : aucune annonce de stratégie dans les premiers tours, le temps que l'ingénieur ait
-- des mesures. Course simulée de 1000 s (tours de 100 s, SC au tour 2) : ni box, ni fenêtre, ni tour optimal, ni
-- duel, ni carburant, ni temps cible avant que le plan soit prêt (au plus tôt à la fin du tour 3) ; la fenêtre
-- réglementaire ouverte à 200 s est dite par le spotter, sans tour optimal ; la fenêtre du plan est annoncée ensuite.
-- Stratégie par composé (Beta 2.2.0) : voiture à deux composés secs (M monté, H) et un pluie, règle F1 publiée par
-- AdvancedIA (clé AdvancedIA.tyres, M déjà roulé) : le plan monte H à l'arrêt, le dit avec la fenêtre, le publie
-- (pitplan compound=H) et l'overlay Stratégie montre « M → H ».
local function compoundRace(key,setupLab,api)
 H.raceDt=0.1
 -- api : noms d'AC (ac.getTyresName, ac.getTyresLongName, ac.areTyresLegal), comme en jeu ; sinon ceux de tyres.ini.
 local saved={ac.getTyresName,ac.getTyresLongName,ac.areTyresLegal}
 if api then
  ac.getTyresName=function(_,i) return api.short[i] or '' end
  ac.getTyresLongName=function(_,i) return api.long[i] or '' end
  ac.areTyresLegal=function(short) return api.illegal[short]~=true end
 end
 if setupLab then H.extraFiles={[H.appsDir..'/SetupLab/manifest.ini']='[ABOUT]'..string.char(10)..'NAME=SetupLab'..string.char(10)} end
 H.carIni={['tyres.ini']={
   FRONT={WEAR_CURVE='(0=98|2=100|10=99|20=96|30=91)',SHORT_NAME='M',NAME='Medium',DX_REF='1.30',DY_REF='1.30'},
   REAR={WEAR_CURVE='(0=98|2=100|10=99|20=96|30=91)',DX_REF='1.30',DY_REF='1.30'},
   FRONT_1={WEAR_CURVE='(0=98|2=100|20=99|40=96|60=91)',SHORT_NAME='H',NAME='Hard',DX_REF='1.28',DY_REF='1.28'},
   REAR_1={WEAR_CURVE='(0=98|2=100|20=99|40=96|60=91)',DX_REF='1.28',DY_REF='1.28'},
   FRONT_2={WEAR_CURVE='(0=98|2=100|10=99)',SHORT_NAME='W',NAME='Wet',DX_REF='1.1',DY_REF='1.1'},
   REAR_2={WEAR_CURVE='(0=98|2=100|10=99)',DX_REF='1.1',DY_REF='1.1'}},
  ['car.ini']={FUEL={MAX_FUEL='100'},PIT_STOP={TYRE_CHANGE_TIME_SEC='10',FUEL_LITER_TIME_SEC='0.4'}}}
 -- Quatrième composé (tendres, plus rapides) seulement avec les noms d'AC : non autorisé dans ce test.
 if api then
  local ty=H.carIni['tyres.ini']
  ty.FRONT_3={WEAR_CURVE='(0=98|2=100|10=99|20=96|30=91)',SHORT_NAME='S',NAME='Soft',DX_REF='1.36',DY_REF='1.36'}
  ty.REAR_3={WEAR_CURVE='(0=98|2=100|10=99|20=96|30=91)',DX_REF='1.36',DY_REF='1.36'}
 end
 local Voice=require('src/voice'); local new=Voice.new
 Voice.new=function(port) local v=new(port); v.logMax=5000; return v end
 local plans={}
 H.onStep=function(now,e)
  -- Arrêt obligatoire dû (le joueur ne s'arrête jamais dans cette course), comme AdvancedIA le publie.
  e.incidents.playerPitDue=1
  if key then H.store['AdvancedIA.tyres']=string.format(key,math.floor(now/5)*5) end
  if setupLab then H.store['SetupLab.state']=string.format(setupLab,math.floor(now)) end
  local s=H.store['SpotterEngineer.pitplan']
  if s and s:find('state=planned',1,true) then plans[#plans+1]=s end
 end
 local ok,err=pcall(race,true,1000,true)
 Voice.new=new; H.raceDt=nil; H.onStep=nil; H.carIni=nil; H.extraFiles=nil
 ac.getTyresName,ac.getTyresLongName,ac.areTyresLegal=saved[1],saved[2],saved[3]
 if not ok then error(err,0) end
 return plans
end
function T.compound_plan_with_f1_rule()
 local plans=compoundRace('v=1;rule=1;used=M;stamp=%d')
 check(#H.logs==0,'errors: '..table.concat(H.logs,' | '))
 local t=SPE_TEST.app.engineer.strategist
 check(t.car and t.car.compoundCount==3,'three compounds read: '..tostring(t.car and t.car.compoundCount))
 check(#plans>0,'a stop planned')
 local withH=false
 for _,s in ipairs(plans) do
  check(s:match('^v=1;lap=%d+;compound=[%w_]+;state=planned;window=%d+%-%d+;boxcalls=[01];stamp=%d+$') and #s<=160,'pitplan v1: '..s)
  if s:find('compound=H;',1,true) then withH=true end
  check(not s:find('compound=W;',1,true),'never wet tyres on a dry track')
 end
 check(withH,'hards planned under the F1 rule: '..tostring(plans[#plans]))
 local said=false
 for _,e in ipairs(SPE_TEST.app.voice.log) do
  if e.role=='engineer' and (e.key=='window' or e.key=='box' or e.key=='tyrePlan') and e.text:find('(H)',1,true) then said=true end
 end
 check(said,'compound to fit said by the engineer')
 check(played('FR/270_on_monte.wav') and played('FR/278_durs.wav'),'compound clips played')
 check(texted('PNEUS') and texted('M → H'),'strategy overlay shows the compounds')
end
-- Même course sans la règle (clé rule=0) : les mediums, plus rapides, restent au plan.
function T.compound_plan_without_rule_keeps_the_faster()
 local plans=compoundRace('v=1;rule=0;used=M;stamp=%d')
 check(#H.logs==0,'errors: '..table.concat(H.logs,' | '))
 check(#plans>0,'a stop planned')
 check(plans[#plans]:find('compound=M;',1,true),'mediums kept: '..plans[#plans])
end
-- Préréglage de SetupLab (pitc=H, accord du 12/11/2026) : H reste au plan et publié ; l'ingénieur conseille seulement
-- les mediums, plus rapides (« Ce serait plus rapide avec les mediums »), une fois par relais.
function T.compound_advice_keeps_setuplab_preset()
 compoundRace('v=1;rule=0;used=M;stamp=%d','v=1;kind=race;ver=v4;fuel=-1;fpl=-1;stint=-1;compound=M;phot=27.5,27.5,27.9,27.9;tune=idle;readyN=4;stamp=%d;pitc=H;stops=1;tlap=-1;tdl=-;tv=-;tch=-;tid=7')
 check(#H.logs==0,'errors: '..table.concat(H.logs,' | '))
 local s=H.store['SpotterEngineer.pitplan']
 local t=SPE_TEST.app.engineer.strategist
 check(t.setupPitc=='H','SetupLab preset read: '..tostring(t.setupPitc))
 local advice,n=nil,0
 for _,e in ipairs(SPE_TEST.app.voice.log) do if e.key=='tyreAdvice' then advice=e; n=n+1 end end
 check(advice and advice.text:find('(M)',1,true) and advice.role=='engineer','mediums advised: '..tostring(advice and advice.text))
 check(n<=2,'advice said once per stint: '..n)
 local planned=false
 for _,e in ipairs(SPE_TEST.app.voice.log) do if e.key=='window' and e.text:find('(H)',1,true) then planned=true end end
 check(planned,'the preset compound stays in the plan')
end
-- Noms d'AC comme en jeu (ac.getTyresName…), avec des tendres non autorisés (ac.areTyresLegal) : jamais au plan, ni
-- publiés ; la règle F1 fait toujours monter les durs.
function T.compound_plan_with_ac_names()
 local plans=compoundRace('v=1;rule=1;used=M;stamp=%d',nil,{short={[0]='M','H','W','S'},long={[0]='Medium','Hard','Wet','Soft'},illegal={S=true}})
 check(#H.logs==0,'errors: '..table.concat(H.logs,' | '))
 local t=SPE_TEST.app.engineer.strategist
 check(t.car.compoundCount==4 and t.car.compounds[3].legal==false and t.car.compounds[2].kind=='wet','AC names read: '..tostring(t.car.compoundCount))
 check(#plans>0,'a stop planned')
 for _,s in ipairs(plans) do check(not s:find('compound=S;',1,true),'illegal softs never planned: '..s) end
 check(plans[#plans]:find('compound=H;',1,true),'hards under the F1 rule: '..plans[#plans])
end
function T.no_strategy_call_in_first_laps()
 H.raceDt=0.1
 local Voice=require('src/voice'); local new=Voice.new
 Voice.new=function(port) local v=new(port); v.logMax=5000; return v end
 local Strategist=require('src/strategist'); local step=Strategist.step
 local readyAt,readyLaps=nil,nil
 Strategist.step=function(t,ctx)
  local r=step(t,ctx)
  if t.ready and not readyAt then readyAt=H.clock; readyLaps=ctx.F.cars[ctx.F.player].laps end
  return r
 end
 local ok,err=pcall(race,true,1000,false)
 Voice.new=new; Strategist.step=step; H.raceDt=nil
 if not ok then error(err,0) end
 check(readyAt and readyLaps>=3,'plan ready after lap 3 at the earliest: '..tostring(readyLaps)..' laps at '..tostring(readyAt))
 local STRAT={box=true,boxNeutral=true,window=true,duel=true,fuel=true,fuelOk=true,map=true,target=true,tyrePlan=true,tyreAdvice=true}
 local windowOpen,windowAfter=nil,false
 for _,e in ipairs(SPE_TEST.app.voice.log) do
  if e.role=='engineer' and (STRAT[e.key] or e.key=='pitCall') then
   check(e.at>=readyAt,string.format('engineer strategy call before the plan is ready: « %s » at %.0f s (ready at %.0f s)',e.text,e.at,readyAt))
  end
  if e.key=='pitCall' and e.at<readyAt then windowOpen=e end
  if e.key=='window' and e.at>=readyAt then windowAfter=true end
 end
 check(windowOpen and windowOpen.role=='spotter' and not windowOpen.text:find('optimal',1,true),'regulation window open said by the spotter, rule only: '..tostring(windowOpen and windowOpen.text))
 check(windowAfter,'plan window announced once ready')
end
-- Budget de la radio (1.3.0 : appels plus nombreux et plus tôt, jamais du harcèlement). Course simulée de 1000 s (tours
-- de 100 s, SC au tour 2, côte à côte, arrêt d'une IA) : annonces dites par rôle sur toute la course et sur la pire
-- minute, hors sécurité (priorités 1 et 2 : jamais retenues). Référence de la 1.2.0 relevée le 10/11/2026 : spotter 5 (2 sur la
-- pire minute), ingénieur 9 (2) ; 1.3.0 : spotter 9 (3), ingénieur 8 (2). Plafonds : RADIO_BUDGET.
local RADIO_BUDGET={spotter=14,engineer=12,spotterMinute=4,engineerMinute=3}
function T.radio_budget_full_race()
 H.raceDt=0.1
 local Voice=require('src/voice'); local new=Voice.new
 Voice.new=function(port) local v=new(port); v.logMax=5000; return v end
 local ok,err=pcall(race,true,1000,false)
 Voice.new=new; H.raceDt=nil
 if not ok then error(err,0) end
 local total={spotter=0,engineer=0}; local at={spotter={},engineer={}}
 for _,e in ipairs(SPE_TEST.app.voice.log) do
  if e.spoken and e.prio>=3 and total[e.role] then total[e.role]=total[e.role]+1; local l=at[e.role]; l[#l+1]=e.at end
 end
 local function worst(l) local w=0; for k=1,#l do local n=0; for j=k,#l do if l[j]-l[k]<60 then n=n+1 end end; if n>w then w=n end end; return w end
 local out={spotter=total.spotter,engineer=total.engineer,spotterMinute=worst(at.spotter),engineerMinute=worst(at.engineer)}
 print(string.format('radio budget: spotter %d (worst minute %d), engineer %d (worst minute %d)',out.spotter,out.spotterMinute,out.engineer,out.engineerMinute))
 for k,v in pairs(RADIO_BUDGET) do if v>0 then check(out[k]<=v,string.format('radio budget %s: %d > %d',k,out[k],v)) end end
end
-- Course du 05/11/2026 à 14:17 : avis « même composé » au départ, le spotter est resté muet jusqu'à la mi-tour. Avec
-- l'avis en attente, le côte à côte (40 à 44 s) et les autres annonces doivent marcher, sans erreur ; l'avis est dit à
-- la mi-tour (vers 43 s).
function T.spotter_works_while_start_notice_waits()
 H.onStep=function(now,e)
  if now>=1 and e.incidents.messageId==0 then
   e.incidents.messageId=1; e.incidents.messageKind='pitPlanSame'; e.incidents.messageValue=0; e.incidents.messageExtra=0
   e.ownTitle='Stratégie des stands'; e.ownText='Stratégie des stands : même composé prévu (SS)'
  end
 end
 local ok,err=pcall(race,true,60,false)
 H.onStep=nil
 if not ok then error(err,0) end
 check(#H.logs==0,'errors: '..table.concat(H.logs,' | '))
 local side=false
 for _,p in ipairs(H.played) do if p:find('FR/36_',1,true) or p:find('FR/37_',1,true) then side=true end end
 check(side,'side by side called while the start notice waits')
 check(played('FR/127_strategie_meme_compose.wav'),'start notice said after half a lap')
end
-- Journal de session : en-tête, réglages, liaison, activité, séance, tours, radio, point d'état, plan prêt.
function T.journal_written()
 race(true,450,false)
 check(#H.logs==0,'errors: '..table.concat(H.logs,' | '))
 local text=H.files[H.appsDir..'/SpotterEngineer.log'] or ''
 for _,want in ipairs({'=== SpotterEngineer','réglages : langue FR','liaison : connected','spotter et ingénieur : actifs',
  'tour 1 fini : ','radio spotter p','(dite)','état : P','voiture(s) à moins de 30 m','plan prêt : ',
  -- Audit du 14/12/2026 : temps de chargement par étape.
  'chargement : ','modules ','voix ','mise à jour '}) do
  check(text:find(want,1,true),'journal line missing: '..want..'\n'..text:sub(1,600))
 end
 -- Une ligne par événement, horodatée : date, temps de séance, tour.
 check(text:match('\n%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d +[%d%.]+ T%d'),'timestamped lines')
 -- Version de l'app : celle du manifeste (une seule source), dans le journal et l'en-tête.
 local version=APP_MANIFEST:match('\nVERSION%s*=%s*([^\r\n]+)')
 check(version and SPE_TEST.app.version==version and text:find('=== SpotterEngineer '..version,1,true),'version from the manifest: '..tostring(SPE_TEST.app.version))
end
function T.no_message_spam_over_ten_laps()
 H.raceDt=0.1
 -- Journal assez long pour toute la course (40 entrées en jeu) : même module que celui chargé par l'app.
 local Voice=require('src/voice'); local new=Voice.new
 Voice.new=function(port) local v=new(port); v.logMax=5000; return v end
 race(true,1000,false)
 Voice.new=new; H.raceDt=nil
 local log=SPE_TEST.app.voice.log
 local RC={neutral=true,scIn=true,red=true,restart=true,zone=true,slippery=true,white=true,blackWhite=true,blackOrange=true,black=true,
  chequered=true,standing=true,pitLaneClosed=true,pitCall=true,stint=true,trackState=true,pitWaived=true,grid=true,blue=true,
  giveBack=true,penalty=true,delta=true,box=true,vscEnding=true}
 local perLap={}; local lastText={}
 for _,e in ipairs(log) do
  if e.spoken and e.key and not e.key:find('^side:') and e.kind~='aai' then
   local lap=math.floor(e.at/100)
   if not RC[e.key] and not e.key:find('^panel:') then perLap[lap]=(perLap[lap] or 0)+1 end
   local prev=lastText[e.text]
   check(not prev or e.at-prev>=150,'repeated within 150 s: « '..e.text..' » at '..math.floor(e.at)..' s')
   lastText[e.text]=e.at
  end
 end
 local total,laps=0,0
 for lap=2,9 do total=total+(perLap[lap] or 0); laps=laps+1 end
 check(total/laps<=3,string.format('%.1f information calls per lap (laps 3 to 10)',total/laps))
 check(#log>0,'the race produced radio messages')
 -- Les annonces de position font partie du compte (au moins la première, à la fin du tour 2).
 local positions=0
 for _,e in ipairs(log) do if e.key=='position' and e.spoken then positions=positions+1 end end
 check(positions>=1,'position called during the race: '..positions)
 -- Écarts dits au plus 3 s après le passage de la ligne (jamais en retard derrière d'autres informations).
 local gaps=0
 for _,e in ipairs(log) do if e.key=='gaps' then gaps=gaps+1; check(e.spoken and e.at-e.queued<=3,string.format('gap spoken %.1f s after the line',e.at-e.queued)) end end
 check(gaps>=3,'gaps called during the race: '..gaps)
end
-- Un overlay en erreur ne masque pas les autres ; l'erreur est comptée (diagnostic).
function T.overlay_error_is_isolated()
 race(true,10,false)
 local app=SPE_TEST.app
 local O=require('src/overlays'); local draw=O.draw.spotter
 O.draw.spotter=function() error('test') end
 local before=app.errors.count
 H.windowIds={}; script.SPE__HUD()
 O.draw.spotter=draw
 check(H.windowIds['SpotterEngineer_d1_engineer'] and H.windowIds['SpotterEngineer_d1_strategy'],'other overlays still drawn')
 check(app.errors.count==before+1,'error counted once: '..(app.errors.count-before))
 check(H.fonts==0 and H.clips==0,'fonts and clips balanced after the error')
end
-- Chaque fichier attendu existe, pour l'anglais (vox/EN de l'app) et le pack FR (packs/FR/vox du dépôt des langues) :
-- annonces, nombres, durées, positions, voix féminine (F/), « un » accordé.
function T.every_clip_file_exists()
 local Catalog=require('src/catalog')
 local have={}; for _,f in ipairs(VOX) do have[f]=true end
 local missing={}
 Catalog.eachFile(function(rel) if not have[rel] then missing[#missing+1]=rel end end)
 check(#missing==0,'missing clips: '..table.concat(missing,', '))
 -- Aucun fichier en trop (clip retiré du catalogue) : le disque compte exactement Catalog.fileCount() clips.
 local expected={}
 -- Tous les fichiers attendus, voix féminine du spotter comprise (F/).
 Catalog.eachFile(function(rel) expected[rel]=true end)
 local extra={}
 for _,f in ipairs(VOX) do if not expected[f] then extra[#extra+1]=f end end
 check(#extra==0,'files not in the catalog: '..table.concat(extra,', '))
 check(#VOX==Catalog.fileCount(),string.format('%d files, %d expected',#VOX,Catalog.fileCount()))
end
-- Détection de l'installation (src/port.lua) : nouveau dossier AdvancedIA d'abord, ancien ACAdvancedIA ensuite, sur la
-- foi du manifeste seulement.
function T.detects_new_and_old_install_folders()
 local Port=require('src/port'); local Link=require('src/link')
 local function detect() local a,b,c,d=Port.detect(); return {installed=a,hasBridge=b,release=c,folder=d} end
 -- Nouveau nom seul (Beta 1.49 et suivantes).
 H.files={}; installAai('AdvancedIA',true,'Beta 1.49')
 local r=detect()
 check(r.installed and r.hasBridge and r.release=='Beta 1.49' and r.folder=='AdvancedIA','new folder: '..tostring(r.release)..' '..tostring(r.folder))
 -- Nouveau nom, script principal sans le pont : installé, sans pont.
 H.files={}; installAai('AdvancedIA',false,'Beta 1.49')
 r=detect(); check(r.installed and not r.hasBridge,'new folder without bridge')
 -- Ancien nom seul (installation pas encore migrée).
 H.files={}; installAai('ACAdvancedIA',true,'Beta 1.47')
 r=detect()
 check(r.installed and r.hasBridge and r.release=='Beta 1.47' and r.folder=='ACAdvancedIA','old folder: '..tostring(r.release))
 -- Ancien dossier resté sans manifeste (des fichiers traînent dedans) : absent.
 H.files={}; H.files[H.appsDir..'/ACAdvancedIA/README.md']='x'; H.files[H.appsDir..'/ACAdvancedIA/src/bridge.lua']='x'
 r=detect(); check(not r.installed and not r.hasBridge and r.release=='','old folder without manifest is not an install')
 local k=Link.new(r.installed,r.hasBridge,r.release); Link.step(k,nil,nil,1)
 check(k.state=='absent','old folder without manifest -> '..k.state)
 -- Les deux : le nouveau l'emporte.
 H.files={}; installAai('ACAdvancedIA',false,'Beta 1.47'); installAai('AdvancedIA',true,'Beta 1.49')
 r=detect(); check(r.folder=='AdvancedIA' and r.release=='Beta 1.49' and r.hasBridge,'both: new one wins, got '..tostring(r.folder))
 -- Nouveau dossier sans manifeste (copie en cours) mais ancien complet : l'ancien.
 H.files={}; installAai('ACAdvancedIA',true,'Beta 1.47'); H.files[H.appsDir..'/AdvancedIA/AdvancedIA.lua']="require('src/bridge')"
 r=detect(); check(r.folder=='ACAdvancedIA' and r.release=='Beta 1.47','new folder without manifest skipped')
end
function T.silent_without_bridge()
 race(false,60,true)
 check(#H.logs==0,'errors: '..table.concat(H.logs,' | '))
 check(#H.played==0,'no voice without AdvancedIA: '..tostring(H.played[1]))
 check(texted('SANS PONT') or texted('sans pont'),'no-bridge state shown')
 -- Overlays verrouillés : masqués sans AdvancedIA ; déverrouillé : visible pour être placé.
 check(H.windows==0,'locked overlays hidden without AdvancedIA: '..tostring(H.windows))
 SPE_TEST.app.set('spotterLocked',false); H.texts={}
 script.SPE__HUD()
 check(H.windowIds['SpotterEngineer_d1_spotter'] and not H.windowIds['SpotterEngineer_d1_engineer'],'unlocked overlay shown alone')
 check(texted('DÉVERROUILLÉ'),'unlock hint drawn')
 check(H.fonts==0,'fonts balanced')
end
-- Édition en jeu (1.2.0) : bouton montré quand la souris bouge, caché ensuite ; un clic ouvre le panneau ; pendant
-- l'édition les overlays se déplacent sans toucher au verrou enregistré ; le panneau règle chacun ; TERMINER ferme et
-- verrouille ; Ctrl+Alt+K ouvre et ferme ; bouton coupé : aucune fenêtre.
function T.in_game_editor()
 race(true,30,false)
 local app=SPE_TEST.app
 local E=require('src/editor')
 local function hud() H.windowIds={}; script.SPE__HUD() end
 H.mouse=vec2(-100,-100); hud(); hud()
 check(not H.windowIds[E.ids.launcher],'launcher hidden while the mouse stays still')
 H.mouse=vec2(600,500); hud()
 check(H.windowIds[E.ids.launcher] and not H.windowIds[E.ids.panel],'launcher shown when the mouse moves, panel closed')
 H.clock=H.clock+E.SHOW+0.5; hud()
 check(not H.windowIds[E.ids.launcher],'launcher hidden a few seconds later')
 -- Clic sur le bouton : panneau ouvert, overlays déverrouillés pour la session seulement.
 H.mouse=vec2(610,500); hud()
 H.clickId='##spe_ed_launch'; hud(); H.clickId=nil
 check(app.editing==true,'click opens the editor')
 hud()
 check(H.windowIds[E.ids.panel] and H.windowIds[E.ids.launcher],'panel drawn under the button')
 check(app.cfg.spotterLocked==true and app.cfg.engineerLocked==true,'saved locks untouched while editing')
 H.clock=H.clock+30; hud()
 check(H.windowIds[E.ids.panel],'panel stays open without mouse movement')
 -- Glisser l'overlay Ingénieur : déplacé et choisi dans le panneau.
 local y0=app.cfg.engineerY
 H.activeId='##spe_mv1_engineer'; H.delta=vec2(0,40); hud(); H.activeId=nil; H.delta=nil; hud()
 check(app.cfg.engineerY>=0 and app.cfg.engineerY~=y0 and app.editSel=='engineer','overlay dragged while editing, picked: '..tostring(app.editSel))
 check(app.cfg.engineerLocked==true,'lock setting still saved as locked')
 -- Panneau : choisir la stratégie, la masquer puis la réafficher, bande coupée, recentrer.
 H.clickId='##spe_ed_pick_strategy'; hud(); H.clickId=nil
 check(app.editSel=='strategy','row picks the overlay')
 H.clickId='##spe_ed_show_strategy'; hud(); H.clickId=nil
 check(app.cfg.strategyShow==false,'switch hides the overlay')
 H.clickId='##spe_ed_show_strategy'; hud(); H.clickId=nil
 local accent=app.cfg.strategyAccent
 H.clickId='##spe_ed_acc_strategy'; hud(); H.clickId=nil
 check(app.cfg.strategyShow==true and app.cfg.strategyAccent==not accent,'switches apply')
 app.set('strategyX',300); H.clickId='##spe_ed_center_strategy'; hud(); H.clickId=nil
 check(app.cfg.strategyX==-1,'recenter')
 -- Terminer : panneau fermé, tout verrouillé (un overlay déverrouillé dans la fenêtre l'est aussi).
 app.set('spotterLocked',false)
 H.clickId='##spe_ed_done'; hud(); H.clickId=nil
 check(app.editing==false and app.allLocked(),'done closes and locks')
 hud(); check(not H.windowIds[E.ids.panel],'panel closed')
 -- Ctrl+Alt+K : ouvre, puis ferme.
 local function hotkey() H.keys[0x11]=true; H.keys[0x12]=true; H.keys[0x4B]=true; H.clock=H.clock+1/30; script.update(1/30)
  H.keys[0x4B]=nil; H.clock=H.clock+1/30; script.update(1/30); H.keys[0x11]=nil; H.keys[0x12]=nil end
 hotkey(); check(app.editing==true,'Ctrl+Alt+K opens')
 hotkey(); check(app.editing==false,'Ctrl+Alt+K closes')
 -- Glisser le bouton : déplacé, pas de clic ; position enregistrée dans les réglages.
 H.mouse=vec2(620,500); hud()
 H.activeId='##spe_ed_launch'; H.delta=vec2(12,0); hud(); hud(); H.activeId=nil; H.delta=nil
 H.clickId='##spe_ed_launch'; hud(); H.clickId=nil
 check(app.cfg.editorX>=0 and app.editing==false,'button dragged, not toggled: '..app.cfg.editorX)
 -- Bouton coupé : rien, même souris en mouvement.
 app.set('editButton',false); H.mouse=vec2(700,520); hud()
 check(not H.windowIds[E.ids.launcher],'button off: no window')
 app.set('editButton',true); app.set('editorX',-1); app.set('editorY',-1)
 check(H.fonts==0 and #H.logs==0,'fonts balanced, no error: '..table.concat(H.logs,' | '))
end
-- En-tête de la fenêtre (1.2.0, comme AdvancedIA) : version, en bleu avec le bouton « Mettre à jour · x » quand une
-- version plus récente est publiée (actif partout depuis la Beta 2.3.0 : la copie attend l'arrêt) ; AdvancedIA à mettre à jour d'abord : bouton d'alerte qui ouvre
-- le Diagnostic ; plus de bloc Mise à jour sur l'Accueil (il est dans le Diagnostic).
function T.update_offered_in_header()
 race(true,30,false)
 local app=SPE_TEST.app
 local u=app.updater
 app.updatePort.ready=true
 u.phase='available'; u.release={version='9.9.9',tag='v9.9.9',notes={'Note'},published='2026-11-10',page='https://github.com'}
 app.updateStopped=true; app.set('language','FR')
 H.space=vec2(860,640); script.SPE__MAIN()
 app.view.tab='home'; H.texts={}; H.space=vec2(860,640); script.SPE__MAIN()
 check(texted('METTRE À JOUR · 9%.9%.9'),'header button with the new version')
 check(not texted('^MISE À JOUR$'),'no update block on Home')
 local installs=0; local act=app.updateAct; app.updateAct=function(a) if a=='install' then installs=installs+1 end end
 H.clickId='##spe_upd_header'; script.SPE__MAIN(); H.clickId=nil
 check(installs==1,'header button installs')
 app.updateStopped=false; H.clickId='##spe_upd_header'; script.SPE__MAIN(); H.clickId=nil
 check(installs==2,'header button also works while driving')
 app.updateAct=act
 app.view.tab='diag'; H.texts={}; script.SPE__MAIN()
 local seen={}; for _,x in ipairs(H.texts) do if x:find('MISE') or x:find('NOTES') or x:find('9.9.9',1,true) then seen[#seen+1]=x end end
 check(texted('^MISE À JOUR$') and texted('^NOTES DE VERSION$'),'update block in Diagnostic: '..table.concat(seen,' | '))
 -- Boutons du bloc (Diagnostic) : installer et revenir en arrière à l'arrêt ; en roulant, installer reste actif (Beta
 -- 2.3.0), revenir en arrière est grisé (avant la 1.2.0, ils restaient grisés même à l'arrêt).
 local acts={}; app.updateAct=function(a) acts[#acts+1]=a end
 u.previous='1.1.0'; app.updateStopped=true; script.SPE__MAIN()
 H.clickId='##spe_upd_install'; script.SPE__MAIN(); H.clickId='##spe_upd_rollback'; script.SPE__MAIN(); H.clickId=nil
 check(table.concat(acts,',')=='install,rollback','block buttons work when stopped: '..table.concat(acts,','))
 acts={}; app.updateStopped=false; script.SPE__MAIN()
 H.clickId='##spe_upd_install'; script.SPE__MAIN(); H.clickId='##spe_upd_rollback'; script.SPE__MAIN(); H.clickId=nil
 check(table.concat(acts,',')=='install','install active, rollback greyed while driving: '..table.concat(acts,','))
 app.updateAct=act; u.previous=nil; app.updateStopped=true
 -- AdvancedIA trop ancien : alerte, un clic ouvre le Diagnostic.
 u.phase='failed'; u.error='aaiOld'; u.release.needs='Beta 1.60'
 app.view.tab='home'; H.texts={}; script.SPE__MAIN()
 check(texted("ADVANCEDIA D'ABORD"),'incompatible: warning in the header')
 H.clickId='##spe_upd_header'; script.SPE__MAIN(); H.clickId=nil
 check(app.view.tab=='diag','warning opens Diagnostic')
 -- Échec du téléchargement : alerte, un clic ouvre le Diagnostic (jamais une version bleue sans rien à cliquer).
 u.phase='failed'; u.error='network'; app.view.tab='home'; H.texts={}; script.SPE__MAIN()
 check(texted('ÉCHEC · DIAGNOSTIC'),'failed download: warning in the header')
 H.clickId='##spe_upd_header'; script.SPE__MAIN(); H.clickId=nil
 check(app.view.tab=='diag','failure warning opens Diagnostic')
 -- Fenêtre étroite (760 px), radio coupée, mise à jour proposée : en-tête dessiné sans erreur.
 u.phase='available'; u.error=''; app.updateStopped=true; app.toggleMute(); app.view.tab='spotter'
 local before=app.errors.count
 for _,lang in ipairs({'FR','EN'}) do app.set('language',lang); H.texts={}; H.space=vec2(760,640); script.SPE__MAIN() end
 check(app.errors.count==before and H.fonts==0 and H.clips==0,'narrow window with an update offered')
 app.toggleMute(); app.set('language','FR'); app.updatePort.ready=false; u.phase='idle'; u.release=nil
end
-- Beta 2.0.0 : SuperHUD installé, alertes sonores de son radar actives : le côte à côte lui est laissé ; ses blocs sont
-- évités par les overlays en position automatique.
function T.superhud_radar_and_blocks()
 local pos={}
 local base=ui.transparentWindow
 ui.transparentWindow=function(id,p,size,a,b,content) pos[id]={x=p.x,y=p.y,h=size.y}; return base(id,p,size,a,b,content) end
 local ok,err=pcall(function()
  race(true,50,true)
  check(played('36_voiture_gauche'),'without SuperHUD: car left said')
  local y0=pos['SpotterEngineer_d1_spotter'] and pos['SpotterEngineer_d1_spotter'].y
  check(y0 and y0<550,'without SuperHUD: automatic position: '..tostring(y0))
  H.extraFiles={[H.appsDir..'/SuperHUD/manifest.ini']=table.concat({'[ABOUT]','NAME = SuperHUD','VERSION = 1.9.6-fr',''},string.char(10))}
  H.onStep=function(now) H.store['SuperHUD.state']=string.format('v=1;desk=1;sw=1920;sh=1080;radar=1;stamp=%d;rects=0,250,420,300',math.floor(now)) end
  pos={}
  race(true,50,true)
  check(SPE_TEST.app.has.superhud==true,'SuperHUD detected')
  check(not played('36_voiture_gauche'),'SuperHUD radar on: side by side left to it')
  local sp=pos['SpotterEngineer_d1_spotter']
  check(sp and (sp.y+sp.h<=250 or sp.y>=550),'spotter overlay clear of the SuperHUD block (250 to 550): '..tostring(sp and sp.y))
  local en=pos['SpotterEngineer_d1_engineer']
  check(en and sp and en.y>=sp.y+sp.h and (en.y+en.h<=250 or en.y>=550),'engineer overlay below the spotter, clear of the block: '..tostring(en and en.y))
  local app=SPE_TEST.app
  for _,pg in ipairs({{'spotter','superhudRadar'},{'overlays','superhudAvoid'}}) do
   app.view.tab=pg[1]; app.view.section[pg[1]]=pg[2]; H.texts={}; H.logs={}; H.space=vec2(860,640); script.SPE__MAIN()
   check(#H.logs==0 and H.fonts==0 and H.clips==0,'settings page '..pg[2]..' draws: '..table.concat(H.logs,' | '))
   check(texted('SuperHUD'),'settings page '..pg[2]..' shows SuperHUD')
  end
 end)
 ui.transparentWindow=base; H.onStep=nil; H.extraFiles=nil
 if not ok then error(err,0) end
end
-- Essai du 17/11/2026 (« Tu es P1 » pendant le tour de formation) : départ d'AdvancedIA joué en entier par son vrai
-- pont : tour de formation (FCY), puis grille, feux, extinction (départ arrêté) ou appel puis vert (départ lancé) ; AC
-- compte le tour de formation (passage de la ligne juste après le départ, comme en jeu). Pour le joueur, puis pour une
-- voiture regardée (joueur garé) : avant le départ et au passage de la ligne qui suit, seules les annonces du départ,
-- des drapeaux et des pneus froids ; jamais position, écarts, rythme, carburant, tours restants, voiture qui arrive.
local START_OK={formation=true,standing=true,grid=true,start=true,tyreTemp=true}
-- Marqueurs d'AILineStudio (Beta 2.2.0, src/markers.lua) publiés sur le circuit « testtrack » : installée, clé publiée dès
-- la première seconde (H.onStep), liste complète dans Documents/Assetto Corsa/AILineStudio/markers (notes).
local MARKERS='v=1;key=testtrack;serial=3;count=4;m=0.3000:blind,0.3600:blind,0.5500:narrow,0.8000:merge'
local MARKERS_FILE=table.concat({'; AILineStudio — marqueurs de vigilance (testtrack)','','[MARKER_0]','POS=0.3','KIND=blind','NOTE=Bosse',
 '','[MARKER_1]','POS=0.36','KIND=blind','NOTE=','','[MARKER_2]','POS=0.55','KIND=narrow','NOTE=','','[MARKER_3]','POS=0.8','KIND=merge',
 'NOTE=Fin de variante',''},'\r\n')
local function withMarkers(fn)
 local id,layout,state=ac.getTrackID,ac.getTrackLayout,H.stateDir
 ac.getTrackID=function() return 'testtrack' end; ac.getTrackLayout=function() return '' end
 H.stateDir='C:/Docs/cfg/extension/state'
 H.extraFiles={[H.appsDir..'/AILineStudio/manifest.ini']='[ABOUT]\r\nNAME=AILineStudio\r\nVERSION=Beta 1.0.0\r\n',
  ['C:/Docs/AILineStudio/markers/testtrack.ini']=MARKERS_FILE}
 local ok,err=pcall(fn)
 ac.getTrackID,ac.getTrackLayout,H.stateDir=id,layout,state; H.extraFiles=nil
 if not ok then error(err,0) end
end
local function startPhases(kind,watched)
 local calls={}
 local last=0
 H.onStep=function(now,e)
  if now>=1 then ac.store('AILineStudio.markers',MARKERS) end
  local inc=e.incidents
  if watched and now>=2 then H.cars[0].isRetired=true end
  if now<85 then
   inc.formation=true; inc.neutral=true; inc.neutralMode='fcy'; inc.relaunch=true; inc.rollCall=kind=='roll' and now>=70
  elseif kind=='standing' then
   inc.formation=false; inc.rollCall=false; inc.neutral=false; inc.relaunch=false; inc.neutralMode='local'
   inc.standing=now<88 and 'grid' or now<91 and 'lights' or now<94 and 'go' or 'none'
  else
   inc.formation=false; inc.rollCall=false; inc.neutral=false; inc.relaunch=false; inc.neutralMode='local'; inc.standing='none'
  end
  local app=SPE_TEST and SPE_TEST.app
  if app then for _,x in ipairs(app.voice.log) do if x.serial>last then last=x.serial; calls[#calls+1]=x end end end
 end
 if watched then H.sim.focusedCar=1 end
 race(true,112,false)
 H.onStep=nil; H.sim.focusedCar=nil
 return calls
end
function T.start_phases_say_only_start_calls()
 local entry=require('src/config').index.spectatorRadio
 local old=entry[2]; entry[2]=true
 local ok,err=pcall(function()
  for _,kind in ipairs({'standing','roll'}) do
   for _,watched in ipairs({false,true}) do
    local calls
    withMarkers(function() calls=startPhases(kind,watched) end)
    local bad,seen={}, {}
    for _,x in ipairs(calls) do
     local key=tostring(x.key)
     seen[#seen+1]=string.format('%.1f %s %s',x.queued or x.at or -1,key,tostring(x.text))
     local base=key:match('^([^:]+)')
     local firstSide=key=='side:left' or key=='side:right' or key=='side:three'
     if (x.queued or x.at or 0)<=99 and not START_OK[base] and not firstSide and base~='panel' and base~='test' then bad[#bad+1]=string.format('%.1f %s|%s',x.queued or x.at or -1,key,tostring(x.text)) end
    end
    check(#SPE_TEST.app.markers.list==4,kind..': AILineStudio markers read (silent during the start)')
    check(SPE_TEST.app.F.lap0==1,kind..': formation lap counted by AC taken out of the race laps: '..tostring(SPE_TEST.app.F.lap0))
    check(#seen>=1,kind..': start calls heard')
    check(#bad==0,kind..(watched and ' (watched car)' or ' (player)')..': race calls before the start: '..table.concat(bad,' / '))
   end
  end
 end)
 entry[2]=old
 if not ok then error(err,0) end
end
-- Marqueurs d'AILineStudio dans une course de l'app entière : chacun joué une fois (premier passage ; deux virages
-- aveugles à 8 s d'écart, ou spotter qui vient de parler : le suivant attend un autre tour), jamais avant le premier tour de course, la note du fichier écrite ;
-- réponse au hello d'AILineStudio avec la version du manifeste.
function T.ailinestudio_markers_said_once_and_hello_answered()
 local calls,last={},0
 withMarkers(function()
  H.onStep=function(now)
   if now>=1 then ac.store('AILineStudio.markers',MARKERS) end
   local app=SPE_TEST and SPE_TEST.app
   if app then for _,x in ipairs(app.voice.log) do if x.serial>last then last=x.serial; calls[#calls+1]=x end end end
  end
  race(true,650,false)
  H.onStep=nil
  check(#H.logs==0,'errors: '..table.concat(H.logs,' | '))
  H.broadcasts={}
  local listen=H.sharedListeners['VC_SUITE_SYNC_V1']
  check(listen~=nil,'listening on the suite channel')
  if listen then listen('v=1;type=hello;from=AILineStudio;release=Beta 1.0.0;caps=zones,geometry,markers,telemetry') end
  local version=APP_MANIFEST:match('VERSION%s*=%s*([^\r\n]+)')
  local b=H.broadcasts[1]
  check(b and b.ch=='VC_SUITE_SYNC_V1' and b.data=='v=1;type=ack;from=SpotterEngineer;release='..version,'hello answered: '..tostring(b and b.data))
 end)
 local said,seen={},{}
 for _,x in ipairs(calls) do
  if tostring(x.key):sub(1,7)=='marker:' and x.spoken then said[#said+1]=x; seen[#seen+1]=string.format('%.1f %s',x.queued or x.at or -1,tostring(x.text)) end
 end
 local once={}
 for _,x in ipairs(said) do check(not once[x.key],'said twice: '..x.key); once[x.key]=true end
 check(#said>=3,'markers said (each at most once): '..table.concat(seen,' / '))
 local n={}
 for _,p in ipairs(H.played) do local c=p:match('/(29%d)_[^/]*%.wav$'); if c then n[c]=(n[c] or 0)+1 end end
 check(n['291']==2 and n['292']==1 and (n['293'] or 0)<=1 and not n['290'] and not n['295'],'clips played: two blind corners, merge, narrow at most once ('..table.concat((function() local t={}; for k,v in pairs(n) do t[#t+1]=k..'x'..v end; return t end)(),' ')..')')
 local first,second
 for _,x in ipairs(said) do if x.key:find('0.3000',1,true) then first=x.at elseif x.key:find('0.3600',1,true) then second=x.at end end
 check(first and second and second-first>60,'second blind corner 8 s after the first: on the next lap')
 for _,x in ipairs(said) do check((x.queued or x.at or 0)>90,'after the first racing lap: '..tostring(x.queued or x.at)) end
 local note=false
 for _,x in ipairs(said) do if tostring(x.text):find('(Bosse)',1,true) and tostring(x.text):find('aveugle',1,true) then note=true end end
 check(note,'note of the file written with the call')
end
-- Circuit chargé de marqueurs (16, tous les 250 m, tous les genres) sur la course du budget : jamais plus de 4 annonces
-- du spotter dans une minute, chaque marqueur joué au plus une fois.
function T.radio_budget_with_markers()
 local kinds={'pitexit','blind','merge','narrow','other'}
 local m={}
 for k=0,15 do m[#m+1]=string.format('%.4f:%s',k/16,kinds[k%5+1]) end
 local text='v=1;key=testtrack;serial=1;count=16;m='..table.concat(m,',')
 H.raceDt=0.1
 local Voice=require('src/voice'); local new=Voice.new
 Voice.new=function(port) local v=new(port); v.logMax=5000; return v end
 local ok,err=pcall(withMarkers,function()
  H.onStep=function(now) if now>=1 then ac.store('AILineStudio.markers',text) end end
  race(true,1000,false)
 end)
 Voice.new=new; H.raceDt=nil; H.onStep=nil
 if not ok then error(err,0) end
 local at,keys,count={},{},0
 for _,e in ipairs(SPE_TEST.app.voice.log) do
  if e.spoken and e.prio>=3 and e.role=='spotter' then at[#at+1]=e.at end
  if e.spoken and tostring(e.key):sub(1,7)=='marker:' then count=count+1; keys[e.key]=(keys[e.key] or 0)+1 end
 end
 local w=0; for k=1,#at do local n=0; for j=k,#at do if at[j]-at[k]<60 then n=n+1 end end; if n>w then w=n end end
 local twice={}; for k,v in pairs(keys) do if v>1 then twice[#twice+1]=k end end
 print(string.format('markers budget: %d markers said, spotter worst minute %d',count,w))
 check(w<=RADIO_BUDGET.spotterMinute,'spotter worst minute with markers: '..w)
 check(#twice==0,'markers said twice: '..table.concat(twice,', '))
 check(count>=8,'markers spread over the laps, not dropped: '..count)
end
-- Section WHK Racing (standard des apps WHK Racing, 06/12/2026) : carte compacte de l'Accueil (Beta 2.2.3), à
-- droite et visible sans défiler (fenêtre par défaut et la plus étroite) ; plus d'onglet ; Patreon par les deux boutons, page Overtake d'AdvancedIA et de SetupLab par leur tuile ; tuile de cette
-- app sans lien ; trois tuiles, aucune app non publiée nommée ; logo dessiné ; liens https seulement (Port.openURL).
-- Beta 2.3.2 (fenêtres responsive et nettes, méthode commune des apps WHK Racing, v5 : fenêtre = zoom net) : taille du
-- texte choisie u (0,5 à 1,5, défaut 0,85) ; une fenêtre plus étroite que la mise en page complète (860 × u) réduit tout
-- en proportion, par pas de 0,05, jamais sous 0,5 ; plus large, la page s'élargit ; palier de mise en page ; nouvelle
-- taille appliquée au relâcher du bouton ; bornes et valeur par défaut.
function T.window_text_size()
 race(true,10,false)
 local app=SPE_TEST.app
 local W=require('src/kit'); local Config=require('src/config')
 check(app.cfg.windowScale==0.85 and Config.index.windowScale[3]==0.5 and Config.index.windowScale[4]==1.5,'text size 0.85 by default, 0.5 to 1.5')
 H.space=vec2(860,640); script.SPE__MAIN(); app.view.tab='home'
 -- {largeur, taille choisie, échelle attendue, palier attendu}
 for _,case in ipairs({{731,0.85,0.85,2},{860,0.85,0.85,3},{1920,0.85,0.85,3},{860,1,1,2},{900,1,1,3},{1920,1,1,3},
  {700,0.85,0.8,2},{600,0.85,0.65,3},{480,0.85,0.55,2},{430,0.85,0.5,2},{480,1,0.55,2},{480,0.5,0.5,3},{300,0.85,0.5,1},{860,0.5,0.5,3},
  {1290,1.5,1.5,2},{1350,1.5,1.5,3},{1100,1.5,1.25,2},{640,1.5,0.7,3},{760,1,0.85,2}}) do
  app.set('windowScale',case[2]); H.space=vec2(case[1],640); script.SPE__MAIN()
  local f=W.frame()
  local name=case[1]..' px at '..case[2]..'x'
  check(math.abs(f.s-case[3])<1e-9,name..': scale '..f.s..' (expected '..case[3]..')')
  check(f.tier==case[4],name..': tier '..tostring(f.tier)..' (expected '..case[4]..')')
  check(app.errors.count==0 and H.fonts==0 and H.clips==0,name..': drawn cleanly')
 end
 -- Curseur glissé : la fenêtre garde son échelle tant que le bouton est tenu, puis prend la nouvelle au relâcher.
 app.set('windowScale',1); H.space=vec2(1400,640); script.SPE__MAIN()
 H.mouseDown=true; app.set('windowScale',1.4); script.SPE__MAIN()
 check(W.frame().s==1,'scale kept while the mouse button is held')
 H.mouseDown=false; script.SPE__MAIN()
 check(math.abs(W.frame().s-1.4)<1e-9,'new scale on release')
 app.set('windowScale',0.85); H.space=vec2(860,640); script.SPE__MAIN()
end
function T.whk_section_links()
 H.extraFiles={[H.appsDir..'/SpotterEngineer/whk_logo.png']='png'}
 race(true,10,false)
 H.extraFiles=nil
 local app=SPE_TEST.app
 local Config=require('src/config'); local UI=require('src/ui'); local Port=require('src/port')
 for _,tab in ipairs(Config.tabs) do check(tab~='whk','no WHK Racing tab') end
 check(app.openURL==Port.openURL,'links go through Port.openURL')
 H.space=vec2(860,640); script.SPE__MAIN()
 local opened={}
 app.openURL=function(url) opened[#opened+1]=url end
 app.view.tab='diag'
 H.texts={}; H.images=0; script.SPE__MAIN()
 check(not texted('Nos applications gratuites'),'only on the Home tab')
 app.view.tab='home'; app.view.scroll={}
 H.texts={}; H.images=0; script.SPE__MAIN()
 local function at(pattern) for i,s in ipairs(H.texts) do if s:find(pattern,1,true) then return H.textX[i],H.textY[i] end end end
 local wx=at('WHK RACING'); local _,py=at('SOUTENIR WHK RACING SUR PATREON')
 check(wx and wx>560 and py and py+30<640,'default window: card in the right column, Patreon visible without scrolling')
 check(texted('WHK RACING') and texted('Nos applications gratuites') and texted('SOUTENIR WHK RACING SUR PATREON')
  and texted('CETTE APP') and not texted('SuperHUD'),'French content, published apps only')
 check(H.images==2,'app logo and WHK Racing logo drawn: '..tostring(H.images))
 check(#opened==0,'nothing opened without a click')
 for _,id in ipairs({'whk_patreon','whk_follow'}) do H.clickId='##spe_'..id; script.SPE__MAIN(); H.clickId=nil end
 check(#opened==2 and opened[1]=='https://www.patreon.com/cw/WHKRacing' and opened[2]==opened[1],'both buttons open Patreon')
 H.clickId='##spe_whk_app_AdvancedIA'; script.SPE__MAIN(); H.clickId=nil
 check(opened[3]=='https://www.overtake.gg/downloads/88581/','AdvancedIA tile opens its Overtake page')
 H.clickId='##spe_whk_app_SetupLab'; script.SPE__MAIN(); H.clickId=nil
 check(opened[4]=='https://www.overtake.gg/downloads/87820/','SetupLab tile opens its Overtake page')
 H.clickId='##spe_whk_app_SpotterEngineer'; script.SPE__MAIN(); H.clickId=nil
 check(#opened==4,'this app opens nothing')
 check(#UI.whkApps==3,'three tiles')
 for _,a in ipairs(UI.whkApps) do check(a[2]==false or a[2]=='self' or a[2]:match('^https://www%.overtake%.gg/downloads/%d+/$')~=nil,'Overtake address: '..a[1]) end
 app.set('language','EN'); H.texts={}; script.SPE__MAIN()
 check(texted('Enjoying our free apps?') and texted('SUPPORT WHK RACING ON PATREON') and texted('THIS APP'),'English content')
 app.set('language','FR')
 -- Beta 2.3.2 (méthode v5 : sous sa mise en page complète, la fenêtre se réduit en proportion) : la carte reste à droite
 -- et Patreon visible sans défiler à toutes les tailles, jusqu'à la fenêtre minimale (480 × 390).
 H.space=vec2(760,520); H.texts={}; script.SPE__MAIN()
 -- Libellé du bouton Patreon sur une ou deux lignes selon la mesure (approchée dans l'hôte).
 local nx=at('WHK RACING'); local _,ny=at('SOUTENIR WHK'); local vx=at('TESTER LA VOIX')
 check(nx and vx and nx>400 and vx<100 and ny and ny+25<520,'760 px: card on the right, Patreon visible')
 H.space=vec2(480,390); H.texts={}; script.SPE__MAIN()
 local cx=at('WHK RACING'); local _,cy=at('SOUTENIR WHK'); local tx=at('TESTER LA VOIX')
 check(cx and cy and tx and cx>tx+200 and cy+15<390,'480 x 390: card on the right, Patreon visible without scrolling')
 H.clickId='##spe_whk_patreon'; script.SPE__MAIN(); H.clickId=nil
 H.clickId='##spe_whk_app_AdvancedIA'; script.SPE__MAIN(); H.clickId=nil
 check(#opened==6 and opened[5]==UI.whkPatreon and opened[6]=='https://www.overtake.gg/downloads/88581/','narrow window: links open')
 local spotterOn=app.cfg.spotterOn
 H.clickId='##spe_tile_spotter'; script.SPE__MAIN(); H.clickId=nil
 check(app.cfg.spotterOn==not spotterOn,'narrow window: role tiles switch')
 app.set('spotterOn',spotterOn)
 H.space=vec2(860,640)
 local got
 os.openURL=function(url) got=url end
 check(Port.openURL('https://www.patreon.com/cw/WHKRacing')==true and got=='https://www.patreon.com/cw/WHKRacing','opens https')
 got=nil
 check(Port.openURL('http://example.com/')==false and Port.openURL(nil)==false and got==nil,'refuses anything but https')
 os.openURL=nil
 check(Port.openURL('https://www.patreon.com/cw/WHKRacing')==false,'no browser: nothing, no error')
end
return T
